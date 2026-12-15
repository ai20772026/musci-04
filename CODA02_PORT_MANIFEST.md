# Coda-02 限定内容移植清单

移植目标：`C:\Users\wtt\Downloads\Edge\Coda-09`

移植原则：
- 仅移植下列清单范围。
- 保留 Coda-09 原有接口、数据模型、平台适配和插件框架。
- 优先新增独立文件；修改 Coda-09 原有文件时使用 `CUSTOM: coda02-port` 标记。
- 不迁移清单以外的 Coda-02 页面、逻辑或代码。

## 页面与界面

| 清单项目 | Coda-09 改动位置 | 移植逻辑 |
|---|---|---|
| 推荐页 | 原有 `Sources/Coda/Features/Home/HomeView.swift` 及 Coda-09 主干页面保持不变 | 保留 Coda-09 现有推荐页及共享平台接口，不替换为 Coda-02 整体实现 |
| 探索页 | `Sources/Coda/Features/Explore/Coda02ExploreView.swift` | 新增独立探索页；按聚合平台展示推荐、分类和排行榜，并接入已启用的 MusicFree/MyGo 插件入口 |
| 平台歌单分类 | `Sources/Coda/Features/Explore/ProviderPlaylistCategoriesView.swift`、`Sources/Coda/Features/Navigation.swift` | 新增平台推荐歌单及分类入口；分类列表沿用 Coda-09 平台探索目录 |
| 搜索页 | `Sources/Coda/Features/Pages/SearchView.swift`、`Sources/Coda/Features/Coda02SearchHistory.swift` | 保留 Coda-09 聚合搜索、单平台搜索和分类搜索模型；新增搜索历史、最近 10 条记录、清空和删除交互 |
| 音乐库页及横屏模式 | 原有 `Sources/Coda/Features/Pages/LibraryView.swift` 和 Coda-09 横屏导航保持不变 | 保留 Coda-09 原有音乐库与横屏布局、数据刷新及平台接口，不整页替换 |
| 我的页及本地账户 | `Sources/Coda/Features/Pages/Coda02LocalAccountView.swift` | 新增本地资料卡、头像、名称、签名编辑、本地收藏入口、已登录平台展示、下载/最近播放/设置入口和本地收藏导出 |
| 本地收藏列表 | `Sources/Coda/Features/Pages/Coda02LocalFavoritesView.swift` | 独立展示本地收藏歌曲，支持筛选、排序、播放全部及读取错误恢复 |
| 本地收藏专辑 | `Sources/Coda/Features/Pages/Coda02LocalAlbumFavoritesView.swift` | 独立展示本地收藏专辑、专辑详情跳转和移除操作 |

## 播放页与导航

| 清单项目 | Coda-09 改动位置 | 移植逻辑 |
|---|---|---|
| 播放手势和底部控件布局 | 原有 `Sources/Coda/Features/Player/NowPlayingView.swift`、`NowPlayingArtworkGesture.swift`、`PlayerBar.swift` 保持 Coda-09 主干；新增外部插件流解析接入 | 保留 Coda-09 播放接口与布局，不迁移 Coda-02 播放页整页实现 |
| 导航栏及导航栏上方播放控件 | `Sources/Coda/Features/GlassTabBar.swift`、`Sources/Coda/Features/IOSMainWindow.swift`、`Sources/Coda/Features/MainWindow.swift` | 扩展导航标签为推荐、探索、搜索、音乐库、我的；分别接入独立路径栈和页面切换动画 |
| iOS 26 与兼容 Tab | `Sources/Coda/Features/IOSMainWindow.swift` | 同时接入原生 iOS 26 Tab 和 iOS 16–25 自定义标签界面，保留现有 mini player、缩放及横屏底栏逻辑 |
| 全局动效 | 原有 Coda-09 动效系统保持不变；新增独立探索、搜索历史、本地账户和插件卡片沿用现有主题/交互动效 | 不覆盖 Coda-09 的流体背景、页面切换和导航栏动效实现 |

## 功能

| 清单项目 | Coda-09 改动位置 | 移植逻辑 |
|---|---|---|
| 完整本地账户模块 | `Sources/Coda/Features/Pages/Coda02LocalAccountView.swift` | 本地资料持久化、头像相册选择、名称和签名编辑、平台账号管理入口、本地收藏导出 |
| 本地歌曲收藏存储 | `Sources/Coda/Core/Storage/Coda02LocalFavoritesStore.swift`、`Sources/Coda/Features/Shared/TrackList.swift` | 独立 JSON 本地存储；曲目菜单可添加或移除本地收藏；本地收藏页可播放可用曲目 |
| 本地专辑收藏存储 | `Sources/Coda/Core/Storage/Coda02LocalAlbumFavoritesStore.swift`、`Sources/Coda/Features/Pages/Coda02LocalAlbumFavoritesView.swift`、`Sources/Coda/Features/Detail/AlbumDetailView.swift` | 独立 JSON 本地存储；专辑详情菜单可收藏或取消收藏；收藏页可跳转详情并移除 |
| 聚合搜索 | 原有 `SearchView.swift` 和 `Core/API/Shared/AggregateSearch.swift` 保持 Coda-09 模型 | 保留现有聚合搜索结果合并及失败平台提示 |
| 单平台搜索 | 原有 Coda-09 搜索作用域与 `SearchSession.platform` 保持不变 | 保持平台单独搜索作用域 |
| 分类搜索 | 原有 Coda-09 分类标签、结果分页和分类结果路由保持不变 | 保持综合、单曲、歌手、专辑、歌单分类能力 |
| 搜索历史 | `Sources/Coda/Features/Coda02SearchHistory.swift`、`Sources/Coda/Features/Pages/SearchView.swift` | 使用 `UserDefaults.search.history` 保存最近 10 条；提交或点击热词时记录；支持点击复用、单条删除和全部清空 |

## 插件

| 清单项目 | Coda-09 改动位置 | 移植逻辑 |
|---|---|---|
| nusucfree / MusicFree 兼容 | `Sources/Coda/Core/Plugins/ExternalPluginRuntime.swift`、`Sources/Coda/Core/Plugins/ExternalPluginStore.swift`、`Sources/Coda/Features/Pages/PluginManagementView.swift` | 独立保留 JavaScript 插件运行时、存储、导入、设置、搜索、播放和管理能力；接入 Coda-09 插件设置页入口 |
| MyGo Music 兼容 | 同上；另接入 `Sources/Coda/Features/Explore/Coda02ExploreView.swift` 和搜索作用域 | 独立保留插件脚本运行、账号/设置、社区仓库、搜索、媒体浏览、收藏、播放和流媒体能力 |
| 外部插件搜索 | `Sources/Coda/Features/Pages/ExternalPluginSongSearchView.swift`、`Sources/Coda/Features/Pages/ExternalPluginCatalogSearchView.swift`、`Sources/Coda/Features/Pages/SearchView.swift` | 新增插件作用域和插件聚合搜索展示；聚合和分类搜索仍走 Coda-09 原结果视图 |
| 外部插件浏览与详情 | `Sources/Coda/Features/Detail/ExternalPluginBrowseView.swift`、`Sources/Coda/Features/Detail/ExternalPluginMediaDetailView.swift` | 新增插件主页、分类浏览、专辑/歌单/歌手详情等独立页面，并接入 Coda-09 `Destination` |
| 外部插件平台注册 | `Sources/Coda/Core/Storage/AppPlatformRegistry.swift` | 将已启用的 MusicFree/MyGo 插件加入平台枚举供探索页、搜索作用域和插件入口识别 |
| 外部插件播放路由 | `Sources/Coda/Core/Models/Track.swift`、`Sources/Coda/Core/Player/AudioSources/AudioSource.swift`、`Sources/Coda/Core/Player/AudioSources/AudioSourceResolver.swift` | 在 Coda-09 曲目模型中保留外部插件引用；解析时优先按插件远端 ID 路由流媒体，不替换 Coda-09 播放引擎 |
| 插件兼容管理入口 | `Sources/Coda/Features/Pages/Plugins/PluginsView.swift` | 在现有 Coda-09 插件页中增加 nusucfree/MusicFree、MyGo 两个兼容插件管理入口 |

## 导航目的地

以下 Coda-02 私有目的地已添加到 Coda-09 `Destination`：
- `coda02LocalFavorites`
- `coda02LocalAlbumFavorites`
- `providerPlaylistCategories`
- `externalPluginMedia`
- `externalPluginBrowse`

对应跳转处理位于：
- `Sources/Coda/Features/Navigation.swift`
- `Sources/Coda/Features/IOSMainWindow.swift`
- `Sources/Coda/Features/MainWindow.swift`

## 修改标记

Coda-09 原有文件中的移植修改统一标记：
`CUSTOM: coda02-port`

新增独立移植文件顶部也使用相同标记；不迁移清单以外的 Coda-02 页面和逻辑。
