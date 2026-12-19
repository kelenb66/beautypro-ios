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

    var supported: Bool { ["zip", "pak"].contains(ext) }

    var kindLabel: String {
        switch ext {
        case "zip": return "ZIP 压缩包"
        case "pak": return "PAK 资源"
        case "sig": return "签名文件"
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
    @Published var detail: String = "等待导入资源包"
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
        log.info("可乐美化包 Pro 启动 · v1.1.0 · by可乐")
        log.info("工作区：Documents/BeautyPro")
        bridge = BridgeFactory.make(log: log)
        mode = bridge.mode

        if bridge.available {
            title = "桥接就绪"
            detail = "已获得跨容器访问能力，可直接读写目标容器"
            refreshApps()
        } else {
            title = "导出模式"
            detail = "当前签名无跨容器权限，走解压 / 备份 / 导出流程"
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

    // MARK: - 导入压缩包

    func handleImport(url: URL) {
        guard !busy else { return }
        let accessed = url.startAccessingSecurityScopedResource()
        let name = url.lastPathComponent

        setBusy(true, "解析压缩包", "正在读取 \(name)")
        log.info("导入：\(name)")
        lastImportName = name

        ioQueue.async {
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            let fm = FileManager.default

            // 0. 选中的是文件夹：整目录复制进工作区再扫描
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if isDirectory {
                let stamp = FileOps.timestamp()
                let dest = self.work.extract.appendingPathComponent("DIR_\(stamp)", isDirectory: true)
                do {
                    try FileOps.ensureDirectory(dest)
                    let inner = dest.appendingPathComponent(url.lastPathComponent, isDirectory: true)
                    try fm.copyItem(at: url, to: inner)
                    self.log.ok("目录已导入：\(url.lastPathComponent)")
                    let items = PakScanner.scan(root: inner) { done, total in
                        DispatchQueue.main.async {
                            self.progress = Double(done) / Double(max(total, 1))
                            self.progressText = "指纹计算 \(done)/\(total)"
                        }
                    }
                    self.writeManifest(items: items, note: "导入文件夹 \(url.lastPathComponent)")
                    self.finishSuccess(items, label: "目录 \(url.lastPathComponent)")
                } catch {
                    self.fail("导入目录失败", error.localizedDescription)
                }
                return
            }

            // 1. 先挡掉不支持的压缩格式，别等到解压才报错
            let ext = url.pathExtension.lowercased()
            if ["7z", "rar", "tar", "gz", "bz2", "xz"].contains(ext) {
                self.fail("不支持该格式", "\(ext.uppercased()) 需要先解压成 zip 再导入")
                return
            }

            // 2. 拷进 Inbox
            let inboxURL = self.work.inbox.appendingPathComponent(name)
            try? fm.removeItem(at: inboxURL)
            do {
                try fm.copyItem(at: url, to: inboxURL)
            } catch {
                self.fail("复制失败", error.localizedDescription)
                return
            }

            if url.pathExtension.lowercased() == "pak" {
                // 直接是 pak：不用解压，放进 extract 里当作扫描结果
                let dest = self.work.extract.appendingPathComponent(name)
                try? fm.removeItem(at: dest)
                try? fm.copyItem(at: inboxURL, to: dest)
                let items = PakScanner.scan(root: self.work.extract)
                self.writeManifest(items: items, note: "单个 pak 文件导入")
                self.finishSuccess(items, label: "沙箱工作区（单个 pak）")
                return
            }

            // 2. 解压
            do {
                let reader = try ZipArchiveReader(url: inboxURL)
                self.log.info("压缩包条目 \(reader.entries.count) 个，解压后约 \(FileOps.humanSize(Int64(reader.totalUncompressed)))")
                let stamp = FileOps.timestamp()
                let outDir = self.work.extract.appendingPathComponent("EX_\(stamp)", isDirectory: true)
                try FileOps.ensureDirectory(outDir)
                var lastReport = Date.distantPast
                try reader.extractAll(to: outDir) { done, total, name in
                    let pct = total > 0 ? Double(done) / Double(total) : 0
                    let now = Date()
                    if now.timeIntervalSince(lastReport) > 0.08 || done == total {
                        lastReport = now
                        DispatchQueue.main.async {
                            self.progress = pct
                            self.progressText = "\(done)/\(total) \(name)"
                        }
                    }
                }
                self.log.ok("解压完成：\(outDir.lastPathComponent)")
                let items = PakScanner.scan(root: outDir) { done, total in
                    DispatchQueue.main.async {
                        self.progressText = "指纹计算 \(done)/\(total)"
                        self.progress = Double(done) / Double(max(total, 1))
                    }
                }
                self.writeManifest(items: items, note: "从 \(name) 解压")
                self.finishSuccess(items, label: "解压目录 \(outDir.lastPathComponent)")
            } catch {
                self.fail("解压失败", error.localizedDescription)
                self.log.err("\(error.localizedDescription)")
                DispatchQueue.main.async {
                    self.title = "导入失败"
                    self.detail = error.localizedDescription
                }
            }
        }
    }

    private func writeManifest(items: [PakItem], note: String) {
        let entries = items.map {
            ManifestEntry(name: $0.name, relative: $0.relativePath, source: $0.url.path,
                          size: $0.size, sha256: $0.sha256, kind: $0.kind.rawValue)
        }
        let manifest = ManifestWriter.build(entries: entries, mode: mode,
                                            sourceLabel: lastImportName, note: note)
        if ManifestWriter.write(manifest, to: work.manifest) {
            log.ok("manifest.json 已生成")
        } else {
            log.err("manifest.json 写入失败")
        }
        // 同时留一份到 Export，方便直接通过「文件」App 取走
        ManifestWriter.write(manifest, to: work.export.appendingPathComponent("manifest.json"))
        ManifestWriter.write(manifest, to: backupManifestCopy())
    }

    private func backupManifestCopy() -> URL {
        work.export.appendingPathComponent("manifest_latest.json")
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
            showToast("先导入并识别资源包")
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
        setBusy(true, "导出中", "打包到 Export")
        ioQueue.async {
            let stamp = FileOps.timestamp()
            let dir = self.work.export.appendingPathComponent("EXPORT_\(stamp)", isDirectory: true)
            do {
                try FileOps.ensureDirectory(dir)
                let fm = FileManager.default
                // 把当前扫描结果原样复制过去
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
                guard ["zip", "pak", "sig", "7z", "rar"].contains(ext) else { continue }
                found.append(InboxCandidate(url: u, size: FileOps.fileSize(u)))
            }
        }
        let list = found.sorted { $0.name < $1.name }
        DispatchQueue.main.async { self.inboxItems = list }
        log.info("Inbox 扫描：\(list.count) 个候选文件")
    }

    func importInbox(_ item: InboxCandidate) {
        guard item.supported else {
            showToast("只支持 zip / pak，\(item.ext) 请先自行解压")
            log.warn("跳过不支持的文件：\(item.name)")
            return
        }
        showInbox = false
        handleImport(url: item.url)
    }

    // MARK: - 工具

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
