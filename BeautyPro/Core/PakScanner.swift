//
//  PakScanner.swift
//  可乐美化包 Pro — pak 资源识别
//
//  by可乐
//

import Foundation
import CryptoKit

enum PakKind: String {
    case pak = "PAK"
    case sig = "SIG"
    case ucas = "UCAS"
    case utoc = "UTOC"
    case other = "FILE"

    static func from(_ url: URL) -> PakKind {
        switch url.pathExtension.lowercased() {
        case "pak": return .pak
        case "sig": return .sig
        case "ucas": return .ucas
        case "utoc": return .utoc
        default: return .other
        }
    }
}

struct PakItem: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    let relativePath: String
    let size: Int64
    let sha256: String
    let kind: PakKind
    let modified: Date

    var name: String { url.lastPathComponent }
}

enum PakScanner {

    /// 扫描目录下的资源文件，只对 pak/sig/ucas/utoc 计算指纹，其它文件只统计体积。
    static func scan(root: URL, maxDepth: Int = 4, limit: Int = 600,
                     onEach: ((Int, Int) -> Void)? = nil) -> [PakItem] {
        let files = FileOps.walk(root, maxDepth: maxDepth, limit: limit)
        var result: [PakItem] = []
        for (index, f) in files.enumerated() {
            onEach?(index + 1, files.count)
            let kind = PakKind.from(f)
            let attrs = try? f.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            let size = Int64(attrs?.fileSize ?? 0)
            let modified = attrs?.contentModificationDate ?? Date()
            let hash: String
            switch kind {
            case .pak, .sig, .ucas, .utoc:
                hash = sha256(f)
            case .other:
                hash = "—"
            }
            result.append(PakItem(
                url: f,
                relativePath: relativePath(of: f, under: root),
                size: size,
                sha256: hash,
                kind: kind,
                modified: modified
            ))
        }
        return result.sorted { $0.relativePath < $1.relativePath }
    }

    private static func relativePath(of url: URL, under root: URL) -> String {
        let base = root.standardizedFileURL.path
        let full = url.standardizedFileURL.path
        if full.hasPrefix(base) {
            var rel = String(full.dropFirst(base.count))
            if rel.hasPrefix("/") { rel.removeFirst() }
            return rel
        }
        return url.lastPathComponent
    }

    /// 流式 SHA-256，避免把大 pak 整个读进内存。
    static func sha256(_ url: URL) -> String {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return "读取失败" }
        defer { try? fh.close() }
        var hasher = SHA256()
        while true {
            let chunk: Data?
            do { chunk = try fh.read(upToCount: 1 << 20) } catch { break }
            guard let data = chunk, !data.isEmpty else { break }
            hasher.update(data: data)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
