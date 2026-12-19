//
//  SandboxBridge.swift
//  可乐美化包 Pro — 沙盒桥接层（抽象接口）
//
//  by可乐
//
//  说明：本文件只定义协议与数据模型，不含任何提权实现。
//  桥接层的职责是把「跨容器文件访问」抽象成一组纯粹的读写操作，
//  上层业务（扫描 / 备份 / 覆盖 / 还原）不关心底层到底用哪种方式拿到权限。
//  桥接不可用时会自动切换到 Fallback 导出模式，绝不伪造成功。
//

import Foundation

enum BridgeMode: String {
    case bridge = "BRIDGE"
    case fallback = "FALLBACK"

    var title: String {
        switch self {
        case .bridge: return "桥接模式"
        case .fallback: return "导出模式"
        }
    }
}

struct AppContainerInfo: Identifiable, Hashable {
    let bundleID: String
    let displayName: String
    let bundleURL: URL
    let dataURL: URL?

    var id: String { bundleID }

    var shortName: String {
        if displayName.isEmpty { return bundleID }
        return displayName
    }
}

/// 跨容器文件访问能力。所有方法都必须是「幂等 + 失败可感知」的，
/// 不允许在拿不到权限时假装成功。
protocol SandboxBridge {
    var mode: BridgeMode { get }
    var available: Bool { get }

    func listApplications() -> [AppContainerInfo]
    func dataContainer(for bundleID: String) -> URL?
    func listDirectory(_ url: URL) -> [URL]
    func readFile(_ url: URL) -> Data?
    func writeFile(_ data: Data, to url: URL) -> Bool
    func copyFile(from: URL, to: URL) -> Bool
    func removeFile(at url: URL) -> Bool
    func createDirectory(at url: URL) -> Bool
}

extension SandboxBridge {
    /// 在给定容器里按常见游戏目录顺序寻找 Pak 目录。
    func candidatePakDirectories(in container: URL) -> [URL] {
        let rels = [
            "Documents/Paks",
            "Documents/Saved/Paks",
            "Documents/Content/Paks",
            "Library/Caches/Paks",
            "Library/Application Support/Paks",
            "Paks",
            "Saved/Paks",
            "Content/Paks"
        ]
        var found: [URL] = []
        for rel in rels {
            let u = container.appendingPathComponent(rel)
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: u.path, isDirectory: &isDir), isDir.boolValue {
                found.append(u)
            }
        }
        return found
    }
}
