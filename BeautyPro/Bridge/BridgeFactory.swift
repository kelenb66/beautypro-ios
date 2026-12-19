//
//  BridgeFactory.swift
//  可乐美化包 Pro — 启动时选择模式
//
//  by可乐
//

import Foundation

enum BridgeFactory {

    /// 启动探测：先试 Bridge，失败立刻降级，全程写日志。
    static func make(log: LogStore) -> SandboxBridge {
        log.info("开始探测沙盒桥接能力")
        let passthrough = PassthroughBridge()
        if passthrough.available {
            log.ok("桥接可用：已获得跨容器文件访问能力 → BRIDGE 模式")
            return passthrough
        }
        log.warn("桥接不可用：当前签名未授予跨容器权限 → FALLBACK 导出模式")
        log.info("导出模式仍支持：解压 / 扫描 / 备份 / 生成 manifest / 导出到「文件」")
        return UnavailableBridge()
    }
}
