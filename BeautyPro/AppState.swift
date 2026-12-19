//
//  AppState.swift
//  可乐美化包 Pro — 全局状态与任务编排
//
//  by可乐
//

import Foundation
import SwiftUI

struct InboxCandidate: Identifiable {
    let id = UUID()
    let url: URL
    let size: Int64

    var name: String { url.lastPathComponent }
    var ext: String { url.pathExtension.lowercased() }

    var supported: Bool { ["zip", "pak", "sig", "ucas", "utoc"].contains(ext) }

    var kindLabel: String {
        switch ext {
        case "zip": return "ZIP 压缩包"
        case "pak": return "PAK 资源"
        case "sig": return "签名文件"
        case "ucas": return "UCAS 资源"
        case "utoc": return "UTOC 索引"
        default: return ext.uppercased() + " 文件"
        }
    }
}

final class AppState: ObservableObject {

    enum Phase {
        case intro
        case main
    }

    // MARK: - 状态

    @Published var phase: Phase = .intro
    @Published var mode: BridgeMode = .fallback
    @Published var busy: Bool = false
    @Published var title: String = "待机"
    @Published var detail: String = "等待上传 pak"
    @Published var progress: Double = 0
    @Published var progressText: String = ""
    @Published var paks: [PakItem] = []
    @Published var apps: [AppContainerInfo] = []
    @Published var selectedBundleID: String?
    @Published var backups: [BackupRecord] = []
    @Published var showImporter: Bool = false
    @Published var panelVisible: Bool = true
    @Published var toast: String?
    @Published var lastImportName: String = "—"
    @Published var scanRootLabel: String = "沙箱工作区"
    @Published var shareURL: URL?
    @Published var showShare: Bool = false
    @Published var showInbox: Bool = false
    @Published var inboxItems: [InboxCandidate] = []

    let log = LogStore()
    let work: WorkDirs
    let backups_: BackupManager
    private(set) var bridge: SandboxBridge = UnavailableBridge()

    private let ioQueue = DispatchQueue(label: "com.cola.beautypro.io", qos: .userInitiated)

    // MARK: - 生命周期

    init() {
        let dirs = WorkDirs.make()
        self.work = dirs
        self.backups_ = BackupManager(root: dirs.backup)
    }

    func boot() {
        log.info("可乐美化包 Pro 启动 · v1.2.0 · by可乐")
        log.info("工作区：Documents/BeautyPro")
        bridge = BridgeFactory.make(log: log)
        mode = bridge.mode

        if bridge.available {
            title = "桥接就绪"
            detail = "已获得跨容器访问能力，可直接读写目标容器"
            refreshApps()
        } else {
            title = "导出模式"
            detail = "直接上传 pak 即可识别，备份后按清单手动替换"
        }
        refreshBackups()
        log.info("模式：\(mode.rawValue)（\(mode.title)）")
    }

    // MARK: - 应用列表

    func refreshApps() {
        guard bridge.available else {
            apps = []
            selectedBundleID = nil
            return
        }
        let list = bridge.listApplications()
        DispatchQueue.main.async {
            self.apps = list
            if self.selectedBundleID == nil { self.selectedBundleID = list.first?.bundleID }
            self.log.info("枚举到 \(list.count) 个应用容器")
        }
    }

    var selectedApp: AppContainerInfo? {
        guard let id = selectedBundleID else { return nil }
        return apps.first { $0.bundleID == id }
    }

    // MARK: - 上传 pak（主入口，支持多选）

    /// 单文件入口（Inbox 通道用）。
    func handleImport(url: URL) {
        handleImportSelection([url])
    }

    /// 主入口：一次可以选多个 pak，也可以混选 pak + sig，或 zip、文件夹。
    /// 选中什么就收什么，不做格式门槛，处理不了的逐条报明原因。
    func handleImportSelection(_ urls: [URL]) {
        guard !busy, !urls.isEmpty else { return }

        let names = urls.map { $0.lastPathComponent }
        lastImportName = urls.count == 1 ? names[0] : "\(urls.count) 个文件"
        setBusy(true, "读取资源", urls.count == 1 ? names[0] : "共 \(urls.count) 项")
        log.info("上传 \(urls.count) 项：\(names.joined(separator: "、"))")

        let scoped: [(URL, Bool)] = urls.map { ($0, $0.startAccessingSecurityScopedResource()) }

        ioQueue.async {
            defer {
                for (u, started) in scoped where started {
                    u.stopAccessingSecurityScopedResource()
                }
            }

            let fm = FileManager.default
            let stamp = FileOps.timestamp()
            let dropDir = self.work.extract.appendingPathComponent("PAKS_\(stamp)", isDirectory: true)
            try? FileOps.ensureDirectory(dropDir)

            var collected: [PakItem] = []
            var skipped: [String] = []
            var notes: [String] = []
            let total = max(scoped.count, 1)

            for (index, pair) in scoped.enumerated() {
                let url = pair.0
                self.reportProgress(Double(index) / Double(total),
                                    "处理 \(index + 1)/\(scoped.count) · \(url.lastPathComponent)")

                let ext = url.pathExtension.lowercased()
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false

                // ① 文件夹：整目录复制后扫描
                if isDir {
                    let dest = dropDir.appendingPathComponent(url.lastPathComponent, isDirectory: true)
                    do {
                        if fm.fileExists(atPath: dest.path) { try? fm.removeItem(at: dest) }
                        try fm.copyItem(at: url, to: dest)
                        let items = PakScanner.scan(root: dest)
                        collected.append(contentsOf: items)
                        notes.append("文件夹 \(url.lastPathComponent)")
                        self.log.ok("文件夹已加入：\(url.lastPathComponent)（\(items.count) 个文件）")
                    } catch {
                        skipped.append(url.lastPathComponent)
                        self.log.err("文件夹复制失败：\(url.lastPathComponent) — \(error.localizedDescription)")
                    }
                    continue
                }

                // ② zip：解压后扫描（兼容老包）
                if ext == "zip" {
                    do {
                        let reader = try ZipArchiveReader(url: url)
                        self.log.info("\(url.lastPathComponent)：\(reader.entries.count) 个条目，约 \(FileOps.humanSize(Int64(reader.totalUncompressed)))")
                        let outDir = dropDir.appendingPathComponent("Z\(index)_\(FileOps.timestamp())", isDirectory: true)
                        try FileOps.ensureDirectory(outDir)
                        var lastReport = Date.distantPast
                        try reader.extractAll(to: outDir) { done, all, _ in
                            let now = Date()
                            if now.timeIntervalSince(lastReport) > 0.08 || done == all {
                                lastReport = now
                                self.reportProgress(Double(done) / Double(max(all, 1)),
                                                    "解压 \(done)/\(all)")
                            }
                        }
                        let items = PakScanner.scan(root: outDir)
                        collected.append(contentsOf: items)
                        notes.append("压缩包 \(url.lastPathComponent)")
                        self.log.ok("解压完成：\(url.lastPathComponent)（\(items.count) 个文件）")
                    } catch {
                        skipped.append(url.lastPathComponent)
                        self.log.err("解压失败：\(url.lastPathComponent) — \(error.localizedDescription)")
                    }
                    continue
                }

                // ③ 其它压缩格式：明确拒绝
                if ["7z", "rar", "tar", "gz", "bz2", "xz"].contains(ext) {
                    skipped.append(url.lastPathComponent)
                    self.log.err("跳过 \(url.lastPathComponent)：\(ext.uppercased()) 需先解压，或直接上传 pak")
                    continue
                }

                // ④ 单个资源文件：pak / sig / ucas / utoc
                var target = url
                let insideSandbox = url.standardizedFileURL.path
                    .hasPrefix(self.work.root.standardizedFileURL.path)
                if !insideSandbox {
                    do {
                        var dst = dropDir.appendingPathComponent(url.lastPathComponent)
                        if fm.fileExists(atPath: dst.path) {
                            let base = url.deletingPathExtension().lastPathComponent
                            dst = dropDir.appendingPathComponent("\(base)_\(index).\(url.pathExtension)")
                        }
                        if fm.fileExists(atPath: dst.path) { try? fm.removeItem(at: dst) }
                        try fm.copyItem(at: url, to: dst)
                        target = dst
                    } catch {
                        skipped.append(url.lastPathComponent)
                        self.log.err("复制失败：\(url.lastPathComponent) — \(error.localizedDescription)")
                        continue
                    }
                }

                let kind = PakKind.from(target)
                let size = FileOps.fileSize(target)
                self.reportProgress(Double(index) / Double(total), "计算指纹 \(target.lastPathComponent)")
                let hash: String
                switch kind {
                case .pak, .sig, .ucas, .utoc: hash = PakScanner.sha256(target)
                case .other: hash = "—"
                }
                let modified = (try? target.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
                collected.append(PakItem(
                    url: target,
                    relativePath: target.lastPathComponent,
                    size: size,
                    sha256: hash,
                    kind: kind,
                    modified: modified
                ))
                self.log.ok("已加入：\(target.lastPathComponent) · \(FileOps.humanSize(size))")
            }

            guard !collected.isEmpty else {
                self.fail("没有可用的资源",
                          skipped.isEmpty ? "没读到任何文件" : "已跳过：\(skipped.joined(separator: "、"))")
                return
            }

            let note = notes.isEmpty
                ? "直接上传 \(collected.count) 个文件"
                : notes.joined(separator: "；")
            self.writeManifest(items: collected, note: note)

            if !skipped.isEmpty {
                self.log.warn("跳过 \(skipped.count) 项：\(skipped.joined(separator: "、"))")
            }
            self.finishSuccess(collected, label: "已上传 \(collected.count) 项")
        }
    }

    // MARK: - 清单

    private func writeManifest(items: [PakItem], note: String) {
        let entries = items.map {
            ManifestEntry(name: $0.name, relative: $0.relativePath, source: $0.url.path,
                          size: $0.size, sha256: $0.sha256, kind: $0.kind.rawValue)
        }
        let manifest = ManifestWriter.build(entries: entries, mode: mode,
                                            sourceLabel: lastImportName, note: note)
        if ManifestWriter.write(manifest, to: work.manifest) {
            log.ok("manifest.json 已生成（\(entries.count) 条）")
        } else {
            log.err("manifest.json 写入失败")
        }
        ManifestWriter.write(manifest, to: work.export.appendingPathComponent("manifest.json"))
        ManifestWriter.write(manifest, to: work.export.appendingPathComponent("manifest_latest.json"))
    }

    private func finishSuccess(_ items: [PakItem], label: String) {
        let total = items.reduce(Int64(0)) { $0 + $1.size }
        let pakCount = items.filter { $0.kind == .pak }.count
        DispatchQueue.main.async {
            self.paks = items
            self.scanRootLabel = label
            self.busy = false
            self.progress = 1
            self.progressText = ""
            self.title = "识别完成"
            self.detail = "\(pakCount) 个 pak，共 \(items.count) 个文件，\(FileOps.humanSize(total))"
            self.progress = 0
            Haptics.ok()
        }
        log.ok("识别完成：pak \(pakCount) 个 / 文件 \(items.count) 个 / \(FileOps.humanSize(total))")
    }

    // MARK: - 扫描

    func rescanCurrent() {
        guard !busy else { return }
        let root = currentScanRoot()
        setBusy(true, "重新扫描", root.path)
        log.info("扫描：\(root.path)")
        ioQueue.async {
            let items = PakScanner.scan(root: root)
            self.writeManifest(items: items, note: "重新扫描")
            self.finishSuccess(items, label: root.lastPathComponent)
        }
    }

    private func currentScanRoot() -> URL {
        let fm = FileManager.default
        if let dirs = try? fm.contentsOfDirectory(at: work.extract, includingPropertiesForKeys: nil)
            .filter({ $0.hasDirectoryPath })
            .sorted(by: { $0.lastPathComponent > $1.lastPathComponent }),
           let latest = dirs.first {
            return latest
        }
        return work.extract
    }

    // MARK: - 备份

    func makeBackup() {
        guard !busy else { return }
        guard !paks.isEmpty else {
            showToast("先上传 pak")
            return
        }
        setBusy(true, "备份中", "正在复制 \(paks.count) 个文件")
        let items = paks
        let label = scanRootLabel
        ioQueue.async {
            let record = self.backups_.create(items: items, sourceLabel: label, mode: self.mode, log: self.log)
            DispatchQueue.main.async {
                self.busy = false
                self.progress = 0
                self.progressText = ""
                if let r = record {
                    self.title = "备份完成"
                    self.detail = "\(r.fileCount) 个文件，\(FileOps.humanSize(r.totalSize))"
                    self.refreshBackups()
                    self.showToast("备份已保存")
                    Haptics.ok()
                } else {
                    self.title = "备份失败"
                    self.detail = "没有可备份的文件"
                    Haptics.fail()
                }
            }
        }
    }

    func refreshBackups() {
        let list = backups_.list()
        DispatchQueue.main.async { self.backups = list }
    }

    // MARK: - 还原

    func restore(_ record: BackupRecord) {
        guard !busy else { return }
        setBusy(true, "还原中", record.id)
        let bridgeRef = bridge
        ioQueue.async {
            let result = self.backups_.restore(record, via: bridgeRef, log: self.log)
            DispatchQueue.main.async {
                self.busy = false
                self.progress = 0
                self.progressText = ""
                if result.ok > 0 {
                    self.title = "还原完成"
                    self.detail = "成功 \(result.ok) 项，失败 \(result.fail) 项"
                    self.showToast("已还原 \(result.ok) 项")
                    Haptics.ok()
                } else if result.fail > 0 {
                    self.title = "还原未执行"
                    self.detail = "当前模式无法写入目标容器，请见日志页手动替换方案"
                    self.showToast("导出模式下不可直接还原")
                    Haptics.fail()
                } else {
                    self.title = "还原失败"
                    self.detail = "备份集内容为空"
                    Haptics.fail()
                }
            }
        }
    }

    func deleteBackup(_ record: BackupRecord) {
        try? FileManager.default.removeItem(at: record.dir)
        log.warn("已删除备份集：\(record.id)")
        refreshBackups()
    }

    // MARK: - 导出

    func exportPackage() {
        guard !busy else { return }
        guard !paks.isEmpty else {
            showToast("先上传 pak")
            return
        }
        setBusy(true, "导出中", "打包到 Export")
        ioQueue.async {
            let stamp = FileOps.timestamp()
            let dir = self.work.export.appendingPathComponent("EXPORT_\(stamp)", isDirectory: true)
            do {
                try FileOps.ensureDirectory(dir)
                let fm = FileManager.default
                for item in self.paks {
                    let flat = item.relativePath.replacingOccurrences(of: "/", with: "__")
                    let dst = dir.appendingPathComponent(flat)
                    if !fm.fileExists(atPath: dst.path) {
                        try? fm.copyItem(at: item.url, to: dst)
                    }
                }
                if let m = ManifestWriter.read(self.work.manifest) {
                    ManifestWriter.write(m, to: dir.appendingPathComponent("manifest.json"))
                }
                self.log.ok("导出完成：\(dir.lastPathComponent)（\(self.paks.count) 个文件）")
                DispatchQueue.main.async {
                    self.busy = false
                    self.progress = 0
                    self.progressText = ""
                    self.title = "导出完成"
                    self.detail = "位置：Documents/BeautyPro/Export/\(dir.lastPathComponent)"
                    self.shareURL = dir
                    self.showShare = true
                    Haptics.ok()
                }
            } catch {
                self.fail("导出失败", error.localizedDescription)
            }
        }
    }

    func shareManifest() {
        guard FileManager.default.fileExists(atPath: work.manifest.path) else {
            showToast("还没有生成 manifest.json")
            return
        }
        shareURL = work.manifest
        showShare = true
    }

    // MARK: - Inbox 通道（不经过系统选择器）

    /// 扫描 App 自己「文件」目录里可以直接导入的包。
    /// 路径：文件 App → 我的 iPhone → 可乐美化包 → BeautyPro/Inbox
    func refreshInbox() {
        let fm = FileManager.default
        var found: [InboxCandidate] = []
        let docs = work.root.deletingLastPathComponent()
        for dir in [work.inbox, docs] {
            guard let urls = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }
            for u in urls {
                if u.lastPathComponent == "BeautyPro" { continue }
                let isDir = (try? u.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir { continue }
                let ext = u.pathExtension.lowercased()
                guard ["zip", "pak", "sig", "ucas", "utoc", "7z", "rar"].contains(ext) else { continue }
                found.append(InboxCandidate(url: u, size: FileOps.fileSize(u)))
            }
        }
        let list = found.sorted { $0.name < $1.name }
        DispatchQueue.main.async { self.inboxItems = list }
        log.info("Inbox 扫描：\(list.count) 个候选文件")
    }

    func importInbox(_ item: InboxCandidate) {
        guard item.supported else {
            showToast("\(item.ext.uppercased()) 需先解压，或直接上传 pak")
            log.warn("跳过不支持的文件：\(item.name)")
            return
        }
        showInbox = false
        handleImportSelection([item.url])
    }

    /// Inbox 里支持的文件一次性全导入。
    func importAllInbox() {
        let list = inboxItems.filter { $0.supported }
        guard !list.isEmpty else {
            showToast("Inbox 里没有可导入的文件")
            return
        }
        showInbox = false
        handleImportSelection(list.map { $0.url })
    }

    // MARK: - 工具

    private func reportProgress(_ value: Double, _ text: String) {
        DispatchQueue.main.async {
            self.progress = min(max(value, 0), 1)
            self.progressText = text
        }
    }

    private func setBusy(_ busy: Bool, _ title: String, _ detail: String) {
        DispatchQueue.main.async {
            self.busy = busy
            self.title = title
            self.detail = detail
            self.progress = 0
            self.progressText = ""
        }
    }

    private func fail(_ title: String, _ detail: String) {
        DispatchQueue.main.async {
            self.busy = false
            self.progress = 0
            self.progressText = ""
            self.title = title
            self.detail = detail
            Haptics.fail()
        }
        log.err("\(title)：\(detail)")
    }

    func showToast(_ text: String) {
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.2)) { self.toast = text }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                withAnimation(.easeIn(duration: 0.25)) {
                    if self.toast == text { self.toast = nil }
                }
            }
        }
    }
}
