//
//  PassthroughBridge.swift
//  可乐美化包 Pro — Bridge 模式实现
//
//  by可乐
//
//  设计前提：本进程若已经持有跨容器访问权限（例如由签注配置授予、
//  或运行在已解锁文件系统的环境里），下面的直读实现即可工作。
//  本文件不包含任何提权 / 绕过手段：拿不到权限时 available 直接返回 false，
//  由上层切到 Fallback 模式。宁可降级，也不假装成功。
//

import Foundation

final class PassthroughBridge: SandboxBridge {

    let mode: BridgeMode = .bridge

    /// 应用包容器根目录的常见位置（真机与部分环境的路径差异都覆盖）。
    private let bundleRoots = [
        "/var/containers/Bundle/Application",
        "/private/var/containers/Bundle/Application"
    ]

    private let dataRoots = [
        "/var/mobile/Containers/Data/Application",
        "/private/var/mobile/Containers/Data/Application"
    ]

    // MARK: - 可用性探测

    /// 能不能真的列目录，是唯一可信的判据。
    /// 只判断 isReadableFile 是不够的——目录存在但无权限时同样返回 false，
    /// 所以这里必须实际读一次内容。
    var available: Bool {
        for root in bundleRoots {
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: root, isDirectory: &isDir), isDir.boolValue else {
                continue
            }
            if let items = try? FileManager.default.contentsOfDirectory(atPath: root), !items.isEmpty {
                return true
            }
        }
        return false
    }

    // MARK: - 应用枚举

    func listApplications() -> [AppContainerInfo] {
        var result: [AppContainerInfo] = []
        for root in bundleRoots {
            guard let entries = try? FileManager.default.contentsOfDirectory(atPath: root) else { continue }
            for entry in entries where !entry.hasPrefix(".") {
                let dir = URL(fileURLWithPath: root).appendingPathComponent(entry)
                guard let bundle = firstAppBundle(in: dir) else { continue }
                let info = bundleInfo(bundle)
                guard let bundleID = info.id, !bundleID.isEmpty else { continue }
                if bundleID.hasPrefix("com.apple.") { continue }
                result.append(AppContainerInfo(
                    bundleID: bundleID,
                    displayName: info.name,
                    bundleURL: bundle,
                    dataURL: dataContainer(for: bundleID)
                ))
            }
        }
        // 去重 + 名称排序
        var seen = Set<String>()
        let unique = result.filter { seen.insert($0.bundleID).inserted }
        return unique.sorted { $0.bundleID < $1.bundleID }
    }

    private func firstAppBundle(in dir: URL) -> URL? {
        guard let children = try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        ) else { return nil }
        return children.first { $0.pathExtension == "app" }
    }

    private func bundleInfo(_ bundle: URL) -> (id: String?, name: String) {
        let plist = bundle.appendingPathComponent("Info.plist")
        guard let dict = NSDictionary(contentsOf: plist) else { return (nil, "") }
        let id = dict["CFBundleIdentifier"] as? String
        var name = (dict["CFBundleDisplayName"] as? String)
            ?? (dict["CFBundleName"] as? String)
            ?? ""
        if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
        return (id, name)
    }

    // MARK: - 数据容器

    func dataContainer(for bundleID: String) -> URL? {
        for root in dataRoots {
            guard let entries = try? FileManager.default.contentsOfDirectory(atPath: root) else { continue }
            for entry in entries where !entry.hasPrefix(".") {
                let dir = URL(fileURLWithPath: root).appendingPathComponent(entry)
                let meta = dir.appendingPathComponent(".com.apple.mobile_container_manager.metadata.plist")
                guard let dict = NSDictionary(contentsOf: meta) else { continue }
                if let identifier = dict["MCMMetadataIdentifier"] as? String, identifier == bundleID {
                    return dir
                }
            }
        }
        return nil
    }

    // MARK: - 基础文件操作

    func listDirectory(_ url: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
    }

    func readFile(_ url: URL) -> Data? {
        try? Data(contentsOf: url, options: [.mappedIfSafe])
    }

    func writeFile(_ data: Data, to url: URL) -> Bool {
        (try? data.write(to: url, options: .atomic)) != nil
    }

    func copyFile(from: URL, to: URL) -> Bool {
        let fm = FileManager.default
        try? fm.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
        if fm.fileExists(atPath: to.path) {
            try? fm.removeItem(at: to)
        }
        return (try? fm.copyItem(at: from, to: to)) != nil
    }

    func removeFile(at url: URL) -> Bool {
        (try? FileManager.default.removeItem(at: url)) != nil
    }

    func createDirectory(at url: URL) -> Bool {
        (try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)) != nil
    }
}
