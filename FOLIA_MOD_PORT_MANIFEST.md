# Folia 模组系统移植清单

移植目标：`C:\Users\wtt\Downloads\Edge\Coda-09`

移植原则：
- 优先新增独立文件。
- 修改 Coda-09 原有文件时统一标记 `CUSTOM: folia-mod-port`。
- 保留 Coda-09 原有插件框架、平台适配、播放引擎、登录存储和导航逻辑。
- Folia Electron 专属主进程/渲染进程运行时不直接复用；通过清单兼容、音源平台映射和市场包管理接入 Coda 原生能力。

## 移植范围

| 项目 | Coda-09 文件 | 移植逻辑 |
|---|---|---|
| Folia 模组清单模型 | `Sources/Coda/Core/Mods/FoliaModModels.swift` | 支持 `mod.json` 的 `folium`、id、name、version、source、requires、permission、repository、bugs 等字段 |
| 模组市场目录 | `Sources/Coda/Core/Mods/FoliaModMarketStore.swift` | 读取 Folium 市场 `catalog.json`，缓存目录，校验 HTTPS 下载地址、包大小和 SHA-256 |
| 模组市场搜索 | `Sources/Coda/Core/Mods/FoliaModMarketStore.swift`、`Sources/Coda/Features/Pages/Plugins/FoliaModMarketView.swift` | 按模组 ID、名称、作者、描述、分类、标签、权限和来源搜索市场目录；结果可直接安装或更新 |
| 模组包解包 | `Sources/Coda/Core/Mods/FoliaModArchive.swift` | 使用 Coda-09 原有 ZIP 解包能力定位和校验 `mod.json`；提取到独立的 Folia 模组目录 |
| 已安装模组与启停 | `Sources/Coda/Core/Mods/FoliaModManager.swift` | 持久化已安装模组、内容摘要、来源、启用状态；支持更新、卸载、启停和登录恢复 |
| 音源平台适配 | `Sources/Coda/Core/Mods/FoliaModSourceAdapter.swift` | 将 Folia `netease/qq/kugou/qishui/bodian` 源映射到 Coda-09 原生平台，不替换 Coda 音源实现 |
| 平台登录恢复 | `Sources/Coda/Core/Mods/FoliaModSourceAdapter.swift`、`FoliaModManager.swift` | 启用或启动时恢复对应 Coda-09 平台登录状态，继续使用 Coda 原有 `AccountStore` 与会话凭据 |
| 模组市场界面 | `Sources/Coda/Features/Pages/Plugins/FoliaModMarketView.swift` | 展示已安装模组、市场目录、安装/更新、ZIP 导入、启停和卸载 |
| 插件页入口 | `Sources/Coda/Features/Pages/Plugins/PluginsView.swift` | 在 Coda-09 原插件管理页中新增 Folia 模组系统与市场入口 |
| IPA 自动构建工作流 | `.github/workflows/ios-build.yml` | 新增手动或 main 分支触发的无签名 iOS IPA Archive、打包、校验和 Artifact 上传工作流 |

## 兼容边界

- 已支持：Folia 2 `mod.json` 清单、市场目录、市场搜索、ZIP 包安装、SHA-256 校验、大小校验、已安装模组持久化、启停、与 Coda 原生平台的音源映射和登录恢复。
- 已保留 Coda-09 原生实现：播放引擎、`PluginManager`、`PluginRuntime`、平台登录、平台目录、音源解析和插件签名框架。
- 未作为 Electron 模组直接运行：Folia `main.cjs`、Electron IPC、Node 主进程权限、`client.mjs` 渲染端扩展。
- 未迁移清单以外逻辑：Folia 首页小部件、可视化器、主题、歌词渲染、导出、桌面窗口和 Electron-only 原生模块。

## 原有文件标记

Coda-09 原有文件中的新增或修改位置使用：
`CUSTOM: folia-mod-port`
