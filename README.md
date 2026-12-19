# 可乐美化包 Pro

免越狱侧载的 pak 资源管理工具：**直接上传 pak**（支持多选）→ 识别 → 备份 → 导入 / 还原，zip 与文件夹同样兼容。

- 项目名：可乐美化包 Pro
- Bundle ID：`com.cola.beautypro`
- 最低系统：iOS 15.0
- 作者：**by可乐**
- 工程生成：XcodeGen（仓库里只有 `project.yml`，工程文件由 CI 或本地生成）

## 一、两种模式

| 模式 | 触发条件 | 能做什么 |
|---|---|---|
| **BRIDGE** | 进程真的能列 `/var/containers/Bundle/Application` | 枚举容器、定位数据目录、读写 Paks、备份、覆盖、还原 |
| **FALLBACK** | 探不到权限（普通自签的常态） | 解压、扫描、算指纹、备份到沙箱、生成 manifest.json、导出到「文件」App |

探测逻辑是「实际读一次目录」，不是看文件是否存在。拿不到就降级，**不伪造成功**。

## 二、目录结构

```
project.yml                     XcodeGen 工程描述
BeautyPro/
  BeautyProApp.swift            入口
  AppState.swift                全局状态与任务编排
  Bridge/
    SandboxBridge.swift         桥接协议（只定义接口）
    PassthroughBridge.swift     BRIDGE 实现（直读，无提权代码）
    UnavailableBridge.swift     FALLBACK 占位实现（写操作一律失败）
    BridgeFactory.swift         启动探测与选择
  Core/
    ZipArchiveReader.swift      纯 Swift ZIP 解析 + Compression 解压
    PakScanner.swift            pak 识别 + 流式 SHA-256
    Manifest.swift              manifest.json 模型与读写
    BackupManager.swift         备份 / 还原
    FileOps.swift               目录、体积、递归枚举
    LogStore.swift              运行日志
    Theme.swift                 黑金配色与通用样式
  Views/                        启动页 / 主界面 / 日志 / 关于 / 备份集 / 悬浮面板
.github/workflows/ios-build.yml 云端编译出未签名 ipa
```

## 三、编译

### 云端（无需 Mac）

推送到 `main` 即触发 GitHub Actions（macos-15），产物在 Actions 的 Artifacts 里：

- `BeautyPro-unsigned-ipa` → `BeautyPro-unsigned.ipa`
- `build-log` → 完整编译日志

本地没有 `BeautyPro.xcodeproj` 时，工作流会 `brew install xcodegen` 再 `xcodegen generate`。

### 本地 Mac

```bash
brew install xcodegen
xcodegen generate
open BeautyPro.xcodeproj
```

或命令行直接出 ipa：

```bash
xcodebuild -project BeautyPro.xcodeproj -scheme BeautyPro \
  -sdk iphoneos -configuration Release -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO build
```

## 四、安装

1. **TrollStore**（版本支持时）：直接把 ipa 丢进去装。
2. **AltStore / SideStore / Sideloadly**：用自己的 Apple ID 重签安装（7 天需重签）。

未签名 ipa 没有跨容器权限，安装后默认就是 FALLBACK 模式，走导出流程。

## 五、主流程（直接上传 pak，不需要压缩包）

1. 主界面点「**上传 pak（可多选）**」，在文件 App 里勾选 pak（pak + sig 一起选更好）
2. 自动落进工作区 `Documents/BeautyPro/Extract/PAKS_时间戳/`，实时算 SHA-256
3. 生成 `manifest.json`：文件名、相对路径、沙箱路径、大小、哈希、类型
4. 点「备份当前」留退路，点「导出到文件」把整组 pak + 清单拷到「文件」App
5. 用重签工具的文件管理能力或 Filza，按清单里的路径覆盖目标目录

选 zip 会解压后一起识别，选文件夹会整目录复制后识别——三种入口合并成同一份清单。

## 五之二、FALLBACK 模式怎么替换资源

1. 导入 `xxx.zip`（内含 pak）
2. 看主界面「资源清单」，确认 pak 与 sig 都在
3. 点「备份当前」——先留退路
4. 点「导出到文件」，把 `EXPORT_时间戳` 目录存到「文件」App
5. 用重签工具的文件管理能力，或越狱后的 Filza，把 pak 按 manifest 里的路径覆盖过去

`manifest.json` 里每条都有：文件名、相对路径、原始绝对路径、大小、SHA-256、类型。

## 六、边界

- 不含任何内核 exploit / 提权代码，只做文件层面的读写抽象。
- 不支持 ZIP64、加密 zip、lzma/bzip2 等非 store/deflate 压缩方式——会明确报错。
- GBK/GB18030 文件名的 zip 会尝试二次解码。
- 修改他人游戏资源可能违反该游戏用户协议，仅在你自己拥有或获得授权的环境内使用。

---

by可乐 · 2026
