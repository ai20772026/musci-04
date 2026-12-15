# Folia 模组系统移植清单

## 移植范围

1. 模组清单解析
2. 模组市场目录读取
3. 模组 ZIP 安装与更新
4. 模组启停与卸载
5. 模组市场界面
6. Folia 音源清单到 Coda-09 平台的适配
7. 平台登录恢复
8. 插件设置页入口

## 新增文件及改动逻辑

| 类型 | 文件 | 改动逻辑 |
|---|---|---|
| 新增 | `Sources/Coda/Core/Mods/FoliaModModels.swift` | 定义 Folia `mod.json`、市场目录、市场条目和已安装模组的数据模型 |
| 新增 | `Sources/Coda/Core/Mods/FoliaModArchive.swift` | 解包 ZIP、定位 `mod.json`、校验 id/version/SHA-256，并安装到独立目录 |
| 新增 | `Sources/Coda/Core/Mods/FoliaModManager.swift` | 持久化模组注册表；提供启停、卸载、更新、登录恢复和已适配平台查询 |
| 新增 | `Sources/Coda/Core/Mods/FoliaModMarketStore.swift` | 读取 Folium 市场目录、缓存目录、下载包、校验包大小和 SHA-256 |
| 新增 | `Sources/Coda/Core/Mods/FoliaModMarketStore.swift`、`Sources/Coda/Features/Pages/Plugins/FoliaModMarketView.swift` | 按名称、ID、作者、描述、分类、标签、权限和来源搜索市场；结果可直接安装或更新 |
| 新增 | `Sources/Coda/Core/Mods/FoliaModSourceAdapter.swift` | 将 `netease/qq/kugou/qishui/bodian` 等源映射到 Coda-09 原生平台，并恢复对应登录 |
| 新增 | `Sources/Coda/Features/Pages/Plugins/FoliaModMarketView.swift` | 展示市场、已安装模组、市场安装、ZIP 导入、启停和卸载 |
| 修改 | `Sources/Coda/Features/Pages/Plugins/PluginsView.swift` | 在 Coda-09 插件设置页新增“Folia 模组系统与模组市场”入口；修改处标记 `CUSTOM: folia-mod-port` |
| 新增 | `.github/workflows/ios-build.yml` | 新增无签名 iOS IPA 自动 Archive、打包、校验和 Artifact 上传工作流 |

## 保持不变

- Coda-09 主播放引擎
- Coda-09 `PluginManager`
- Coda-09 `PluginRuntime`
- Coda-09 平台登录存储
- Coda-09 音源解析与播放接口
- Coda-09 导航和页面主干

## 兼容边界

- 支持 Folia 2 的 `mod.json`、市场目录、市场搜索、ZIP 包和源清单映射。
- 支持已兼容源对应 Coda-09 原生平台登录的恢复。
- 不直接运行 Folia 的 `main.cjs`、Electron IPC、`client.mjs` 和 Node 主进程逻辑。
- 不迁移 Folia 首页部件、可视化器、主题、歌词、导出和桌面窗口逻辑。
