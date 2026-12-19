//
//  BackupManager.swift
//  可乐美化包 Pro — 备份 / 还原
//
//  by可乐
//
//  备份永远是「先备份、再覆盖」：还原时按 manifest 里记录的原路径逐条写回。
//  Fallback 模式下还原会明确失败，不会写进沙箱自己骗自己。
//

import Foundation

struct BackupRecord: Identifiable {
    let id: String
    let createdAt: Date
    let dir: URL
    let fileCount: Int
    let totalSize: Int64
    let sourceLabel: String

    var title: String {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f.string(from: createdAt)
    }
}

final class BackupManager {

    let root: URL

    init(root: URL) {
        self.root = root
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    // MARK: - 创建

    func create(items: [PakItem], sourceLabel: String, mode: BridgeMode, log: LogStore) -> BackupRecord? {
        guard !items.isEmpty else {
            log.warn("没有可备份的文件")
            return nil
        }
        let stamp = FileOps.timestamp()
        let dir = root.appendingPathComponent("BK_\(stamp)", isDirectory: true)
        do {
            try FileOps.ensureDirectory(dir)
        } catch {
            log.err("创建备份目录失败：\(error.localizedDescription)")
            return nil
        }

        let fm = FileManager.default
        var entries: [ManifestEntry] = []
        var total: Int64 = 0
        var failCount = 0

        for item in items {
            let flatName = item.relativePath
                .replacingOccurrences(of: "/", with: "__")
            let dest = dir.appendingPathComponent(flatName)
            do {
                if fm.fileExists(atPath: dest.path) { try? fm.removeItem(at: dest) }
                try fm.copyItem(at: item.url, to: dest)
                total += item.size
                entries.append(ManifestEntry(
                    name: item.name,
                    relative: item.relativePath,
                    source: item.url.path,
                    size: item.size,
                    sha256: item.sha256,
                    kind: item.kind.rawValue
                ))
            } catch {
                failCount += 1
                log.err("备份失败：\(item.relativePath) — \(error.localizedDescription)")
            }
        }

        guard !entries.isEmpty else { return nil }

        let manifest = ManifestWriter.build(
            entries: entries,
            mode: mode,
            sourceLabel: sourceLabel,
            note: "备份集，可直接用于还原；Fallback 模式下请用重签工具或文件管理器手动替换"
        )
        ManifestWriter.write(manifest, to: dir.appendingPathComponent("manifest.json"))

        log.ok("备份完成：\(entries.count) 个文件，共 \(FileOps.humanSize(total))")
        if failCount > 0 { log.warn("失败 \(failCount) 项") }

        return BackupRecord(
            id: stamp,
            createdAt: Date(),
            dir: dir,
            fileCount: entries.count,
            totalSize: total,
            sourceLabel: sourceLabel
        )
    }

    // MARK: - 列表

    func list() -> [BackupRecord] {
        let fm = FileManager.default
        guard let dirs = try? fm.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var out: [BackupRecord] = []
        for dir in dirs where dir.lastPathComponent.hasPrefix("BK_") {
            let manifestURL = dir.appendingPathComponent("manifest.json")
            let manifest = ManifestWriter.read(manifestURL)
            let created = (try? dir.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
            let count = manifest?.entries.count ?? 0
            let total = manifest?.entries.reduce(Int64(0)) { $0 + $1.size } ?? 0
            out.append(BackupRecord(
                id: dir.lastPathComponent,
                createdAt: created,
                dir: dir,
                fileCount: count,
                totalSize: total,
                sourceLabel: manifest?.sourceLabel ?? "未知来源"
            ))
        }
        return out.sorted { $0.createdAt > $1.createdAt }
    }

    // MARK: - 还原

    func restore(_ record: BackupRecord, via bridge: SandboxBridge, log: LogStore) -> (ok: Int, fail: Int) {
        let manifestURL = record.dir.appendingPathComponent("manifest.json")
        guard let manifest = ManifestWriter.read(manifestURL) else {
            log.err("备份集缺少 manifest，无法还原")
            return (0, 0)
        }
        guard bridge.available else {
            log.err("当前为 FALLBACK 模式，无法写入目标容器")
            log.info("请用 AltStore/Sideloadly 重签工具或文件管理器，按 manifest 里记录的路径手动替换")
            return (0, manifest.entries.count)
        }

        var ok = 0
        var fail = 0
        for entry in manifest.entries {
            let flatName = entry.relative.replacingOccurrences(of: "/", with: "__")
            let src = record.dir.appendingPathComponent(flatName)
            let dst = URL(fileURLWithPath: entry.source)
            guard FileManager.default.fileExists(atPath: src.path) else {
                log.err("备份文件缺失：\(entry.name)")
                fail += 1
                continue
            }
            if bridge.copyFile(from: src, to: dst) {
                ok += 1
                log.ok("已还原：\(entry.relative)")
            } else {
                fail += 1
                log.err("还原失败：\(entry.relative)")
            }
        }
        return (ok, fail)
    }
}
