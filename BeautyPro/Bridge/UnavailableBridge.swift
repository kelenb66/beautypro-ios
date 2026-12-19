//
//  UnavailableBridge.swift
//  可乐美化包 Pro — Fallback 模式实现
//
//  by可乐
//
//  拿不到跨容器权限时的占位实现：所有写操作一律失败返回，
//  任何调用方都能立刻察觉，不会出现「提示成功但文件没变」。
//

import Foundation

struct UnavailableBridge: SandboxBridge {

    let mode: BridgeMode = .fallback

    var available: Bool { false }

    func listApplications() -> [AppContainerInfo] { [] }

    func dataContainer(for bundleID: String) -> URL? { nil }

    func listDirectory(_ url: URL) -> [URL] {
        // 沙箱内自己的目录仍然可以列，用于展示已解压内容。
        (try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
    }

    func readFile(_ url: URL) -> Data? {
        try? Data(contentsOf: url, options: [.mappedIfSafe])
    }

    func writeFile(_ data: Data, to url: URL) -> Bool { false }

    func copyFile(from: URL, to: URL) -> Bool { false }

    func removeFile(at url: URL) -> Bool { false }

    func createDirectory(at url: URL) -> Bool { false }
}
