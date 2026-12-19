//
//  ZipArchiveReader.swift
//  可乐美化包 Pro — 纯 Swift ZIP 读取（只读，支持 store / deflate）
//
//  by可乐
//
//  不依赖第三方库：中央目录自己解析，deflate 用系统 Compression 框架（原始 DEFLATE）。
//  明确拒绝：ZIP64、加密包、未知压缩算法 —— 报错而不是解出半截垃圾文件。
//

import Foundation
import Compression

struct ZipEntryInfo {
    let name: String
    let method: UInt16
    let crc32: UInt32
    let compressedSize: Int
    let uncompressedSize: Int
    let localHeaderOffset: Int
    let flags: UInt16

    var isDirectory: Bool { name.hasSuffix("/") }
    var isEncrypted: Bool { (flags & 0x0001) != 0 }
}

final class ZipArchiveReader {

    enum ZipError: LocalizedError {
        case notZip
        case zip64
        case encrypted(String)
        case unsupportedMethod(UInt16, String)
        case badEntry(String)
        case corrupt(String)

        var errorDescription: String? {
            switch self {
            case .notZip:
                return "不是有效的 ZIP 压缩包（找不到中央目录）"
            case .zip64:
                return "该包使用 ZIP64 格式，本版本暂不支持"
            case .encrypted(let n):
                return "条目已加密，暂不支持：\(n)"
            case .unsupportedMethod(let m, let n):
                return "不支持的压缩算法 \(m)：\(n)"
            case .badEntry(let n):
                return "条目数据损坏：\(n)"
            case .corrupt(let s):
                return "压缩包结构异常：\(s)"
            }
        }
    }

    private(set) var entries: [ZipEntryInfo] = []
    let url: URL
    let archiveSize: Int

    // MARK: - 初始化

    init(url: URL) throws {
        self.url = url
        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attrs[.size] as? NSNumber)?.intValue ?? 0
        guard size > 22 else { throw ZipError.notZip }
        self.archiveSize = size
        self.entries = try Self.parseCentralDirectory(url: url, size: size)
        guard !self.entries.isEmpty else { throw ZipError.corrupt("中央目录为空") }
    }

    var totalUncompressed: Int {
        entries.reduce(0) { $0 + $1.uncompressedSize }
    }

    // MARK: - 中央目录

    private static let eocdSig: UInt32 = 0x06054b50
    private static let cenSig: UInt32 = 0x02014b50
    private static let locSig: UInt32 = 0x04034b50

    private static func parseCentralDirectory(url: URL, size: Int) throws -> [ZipEntryInfo] {
        let tailLen = min(size, 66_000)
        let fh = try FileHandle(forReadingFrom: url)
        defer { try? fh.close() }

        try fh.seek(toOffset: UInt64(size - tailLen))
        guard let tail = try fh.read(upToCount: tailLen), tail.count == tailLen else {
            throw ZipError.notZip
        }

        // 从尾部往前找 EOCD
        var eocdOffset = -1
        var i = tailLen - 22
        while i >= 0 {
            if tail.u32(i) == eocdSig {
                eocdOffset = i
                break
            }
            i -= 1
        }
        guard eocdOffset >= 0 else { throw ZipError.notZip }

        let entryCount = Int(tail.u16(eocdOffset + 10))
        let cdSize = Int(tail.u32(eocdOffset + 12))
        let cdOffset = Int(tail.u32(eocdOffset + 16))

        if entryCount == 0xFFFF || cdSize == 0xFFFF_FFFF || cdOffset == 0xFFFF_FFFF {
            throw ZipError.zip64
        }
        guard cdOffset >= 0, cdSize > 0, cdOffset + cdSize <= size else {
            throw ZipError.corrupt("中央目录越界")
        }

        try fh.seek(toOffset: UInt64(cdOffset))
        guard let cd = try fh.read(upToCount: cdSize), cd.count == cdSize else {
            throw ZipError.corrupt("中央目录读取失败")
        }

        var result: [ZipEntryInfo] = []
        var p = 0
        while p + 46 <= cdSize {
            guard cd.u32(p) == cenSig else { break }
            let flags = cd.u16(p + 8)
            let method = cd.u16(p + 10)
            let crc = cd.u32(p + 16)
            let compSize = Int(cd.u32(p + 20))
            let uncompSize = Int(cd.u32(p + 24))
            let nameLen = Int(cd.u16(p + 28))
            let extraLen = Int(cd.u16(p + 30))
            let commentLen = Int(cd.u16(p + 32))
            let localOffset = Int(cd.u32(p + 42))

            if compSize == 0xFFFF_FFFF || uncompSize == 0xFFFF_FFFF || localOffset == 0xFFFF_FFFF {
                throw ZipError.zip64
            }
            guard p + 46 + nameLen <= cdSize else { throw ZipError.corrupt("条目名越界") }
            let nameData = cd.subdata(in: (p + 46)..<(p + 46 + nameLen))
            let name = Self.decodeName(nameData)

            result.append(ZipEntryInfo(
                name: name,
                method: method,
                crc32: crc,
                compressedSize: compSize,
                uncompressedSize: uncompSize,
                localHeaderOffset: localOffset,
                flags: flags
            ))
            p += 46 + nameLen + extraLen + commentLen
            if result.count >= entryCount { break }
        }
        return result
    }

    // MARK: - 解压

    /// 解压全部条目到目标目录，返回成功写出的相对路径列表。
    @discardableResult
    func extractAll(to directory: URL,
                    onProgress: ((Int, Int, String) -> Void)? = nil) throws -> [String] {
        let fm = FileManager.default
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)

        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        var written: [String] = []

        try data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) throws in
            guard let base = raw.baseAddress else { throw ZipError.notZip }

            for (index, entry) in entries.enumerated() {
                onProgress?(index + 1, entries.count, entry.name)

                if entry.isEncrypted { throw ZipError.encrypted(entry.name) }

                let dest = try Self.destinationURL(for: entry.name, in: directory)
                if entry.isDirectory {
                    try fm.createDirectory(at: dest, withIntermediateDirectories: true)
                    continue
                }
                try fm.createDirectory(at: dest.deletingLastPathComponent(),
                                       withIntermediateDirectories: true)

                // 本地头：30 字节定长 + 文件名 + 扩展字段
                let lh = entry.localHeaderOffset
                guard lh >= 0, lh + 30 <= raw.count else { throw ZipError.badEntry(entry.name) }
                guard Self.u32(raw, lh) == Self.locSig else { throw ZipError.badEntry(entry.name) }
                let nameLen = Int(Self.u16(raw, lh + 26))
                let extraLen = Int(Self.u16(raw, lh + 28))
                let dataStart = lh + 30 + nameLen + extraLen
                guard dataStart + entry.compressedSize <= raw.count else {
                    throw ZipError.badEntry(entry.name)
                }

                if fm.fileExists(atPath: dest.path) { try? fm.removeItem(at: dest) }
                fm.createFile(atPath: dest.path, contents: nil)
                let out = try FileHandle(forWritingTo: dest)
                defer { try? out.close() }

                switch entry.method {
                case 0:
                    var off = dataStart
                    var left = entry.compressedSize
                    let chunk = 1 << 20
                    while left > 0 {
                        let n = min(chunk, left)
                        let piece = Data(bytes: base.advanced(by: off), count: n)
                        try out.write(contentsOf: piece)
                        off += n
                        left -= n
                    }
                case 8:
                    try Self.inflateRaw(src: base.advanced(by: dataStart),
                                        length: entry.compressedSize,
                                        to: out,
                                        entry: entry.name)
                default:
                    throw ZipError.unsupportedMethod(entry.method, entry.name)
                }
                written.append(entry.name)
            }
        }
        return written
    }

    // MARK: - 原始 DEFLATE

    private static func inflateRaw(src: UnsafeRawPointer,
                                   length: Int,
                                   to handle: FileHandle,
                                   entry: String) throws {
        let bufSize = 1 << 20
        let dst = UnsafeMutablePointer<UInt8>.allocate(capacity: bufSize)
        defer { dst.deallocate() }

        var stream = compression_stream(
            dst_ptr: dst,
            dst_size: bufSize,
            src_ptr: src.assumingMemoryBound(to: UInt8.self),
            src_size: length,
            state: nil
        )

        guard compression_stream_init(&stream, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB) == COMPRESSION_STATUS_OK else {
            throw ZipError.badEntry("\(entry)（inflate 初始化失败）")
        }
        defer { compression_stream_destroy(&stream) }

        let finalize = Int32(COMPRESSION_STREAM_FINALIZE.rawValue)

        while true {
            stream.dst_ptr = dst
            stream.dst_size = bufSize
            let status = compression_stream_process(&stream, finalize)
            let produced = bufSize - stream.dst_size
            if produced > 0 {
                try handle.write(contentsOf: Data(bytes: dst, count: produced))
            }
            if status == COMPRESSION_STATUS_END { break }
            if status == COMPRESSION_STATUS_ERROR {
                throw ZipError.badEntry("\(entry)（deflate 解码失败）")
            }
            if produced == 0 && stream.src_size == 0 { break }
        }
    }

    // MARK: - 文件名解码

    /// 国内打的 zip 常见 GBK / GB18030 文件名，UTF-8 解不开就再试一次。
    private static func decodeName(_ data: Data) -> String {
        if let s = String(data: data, encoding: .utf8) { return s }
        let gb18030 = String.Encoding(rawValue: 0x8000_0632)
        if let s = String(data: data, encoding: gb18030) { return s }
        if let s = String(data: data, encoding: .isoLatin1) { return s }
        return "unknown"
    }

    // MARK: - 路径安全

    private static func destinationURL(for name: String, in dir: URL) throws -> URL {
        var clean = name.replacingOccurrences(of: "\\", with: "/")
        while clean.hasPrefix("/") { clean.removeFirst() }
        let parts = clean.split(separator: "/").map(String.init).filter { !$0.isEmpty && $0 != "." }
        if parts.contains("..") { throw ZipError.badEntry(name) }
        if parts.isEmpty { return dir }
        return parts.reduce(dir) { $0.appendingPathComponent($1) }
    }

    // MARK: - 小端读取（指针版，供解压循环用）

    fileprivate static func u16(_ raw: UnsafeRawBufferPointer, _ offset: Int) -> UInt16 {
        let p = raw.baseAddress!.advanced(by: offset).assumingMemoryBound(to: UInt8.self)
        return UInt16(p[0]) | (UInt16(p[1]) << 8)
    }

    fileprivate static func u32(_ raw: UnsafeRawBufferPointer, _ offset: Int) -> UInt32 {
        let p = raw.baseAddress!.advanced(by: offset).assumingMemoryBound(to: UInt8.self)
        return UInt32(p[0]) | (UInt32(p[1]) << 8) | (UInt32(p[2]) << 16) | (UInt32(p[3]) << 24)
    }
}

// MARK: - Data 小端读取（中央目录解析用）

extension Data {
    func u16(_ offset: Int) -> UInt16 {
        guard offset + 1 < count else { return 0 }
        let i = startIndex + offset
        return UInt16(self[i]) | (UInt16(self[i + 1]) << 8)
    }

    func u32(_ offset: Int) -> UInt32 {
        guard offset + 3 < count else { return 0 }
        let i = startIndex + offset
        return UInt32(self[i])
            | (UInt32(self[i + 1]) << 8)
            | (UInt32(self[i + 2]) << 16)
            | (UInt32(self[i + 3]) << 24)
    }
}
