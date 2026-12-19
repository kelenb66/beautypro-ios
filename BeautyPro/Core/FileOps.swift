//
//  FileOps.swift
//  可乐美化包 Pro — 目录与体积工具
//
//  by可乐
//

import Foundation

struct WorkDirs {
    let root: URL
    let inbox: URL
    let extract: URL
    let backup: URL
    let export: URL
    let manifest: URL

    static func make() -> WorkDirs {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let root = docs.appendingPathComponent("BeautyPro", isDirectory: true)
        let d = WorkDirs(
            root: root,
            inbox: root.appendingPathComponent("Inbox", isDirectory: true),
            extract: root.appendingPathComponent("Extract", isDirectory: true),
            backup: root.appendingPathComponent("Backups", isDirectory: true),
            export: root.appendingPathComponent("Export", isDirectory: true),
            manifest: root.appendingPathComponent("manifest.json")
        )
        for u in [d.root, d.inbox, d.extract, d.backup, d.export] {
            try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        }
        return d
    }
}

enum FileOps {

    static func humanSize(_ bytes: Int64) -> String {
        if bytes < 1024 { return "\(bytes) B" }
        let units = ["KB", "MB", "GB", "TB"]
        var value = Double(bytes) / 1024.0
        var idx = 0
        while value >= 1024 && idx < units.count - 1 {
            value /= 1024.0
            idx += 1
        }
        return String(format: "%.2f %@", value, units[idx])
    }

    static func fileSize(_ url: URL) -> Int64 {
        let v = try? url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(v?.fileSize ?? 0)
    }

    static func ensureDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    /// 清空目录但保留目录本身
    static func emptyDirectory(_ url: URL) {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) else { return }
        for item in items { try? fm.removeItem(at: item) }
    }

    static func timestamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd_HHmmss"
        return f.string(from: Date())
    }

    static func isoNow() -> String {
        let f = ISO8601DateFormatter()
        return f.string(from: Date())
    }

    /// 递归枚举文件，带深度与数量上限，避免在巨大容器里卡死。
    static func walk(_ root: URL, maxDepth: Int = 4, limit: Int = 600) -> [URL] {
        var out: [URL] = []
        let fm = FileManager.default
        func step(_ dir: URL, _ depth: Int) {
            if out.count >= limit || depth > maxDepth { return }
            guard let items = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { return }
            for item in items {
                if out.count >= limit { return }
                let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir {
                    step(item, depth + 1)
                } else {
                    out.append(item)
                }
            }
        }
        step(root, 0)
        return out
    }
}
