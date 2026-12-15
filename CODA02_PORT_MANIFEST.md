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
| 推荐页 | `Sources/Coda/Features/Home/HomeView.swift`、`Sources/Coda/Features/Home/AggregateHomeView.swift` | 保留 Coda-09 数据接口和聚合能力，沿用 Coda-02 的推荐卡片、密集歌曲行、标题间距、封面圆角和流体封面动效 |
| 探索页 | `Sources/Coda/Features/Explore/Coda02ExploreView.swift` | 按平台/插件展示推荐、其他歌单和排行榜；使用 Coda-02 的平台流体卡片、标题层级、页顶间距和卡片交互 |
| 平台歌单分类 | `Sources/Coda/Features/Explore/ProviderPlaylistCategoriesView.swift`、`Sources/Coda/Features/Navigation.swift` | 新增平台推荐歌单及分类入口；分类列表沿用 Coda-09 平台探索目录 |
| 搜索页 | `Sources/Coda/Features/Pages/SearchView.swift`、`Sources/Coda/Features/Coda02SearchHistory.swift` | 移植 Coda-02 横向作用域胶囊、分类胶囊、平台色强调、搜索历史、最近 10 条记录和交互动效 |
| 音乐库页及横屏模式 | `Sources/Coda/Features/Pages/LibraryView.swift`、`Sources/Coda/Features/Pages/Coda02LibraryLandscapeView.swift`、`Sources/Coda/Features/Shared/ProfileDetailLayout.swift` | 移植收藏专辑 3D 横屏轮播、拖拽/辅助技术切换、指示器、流体背景和手机/ iPad 横屏切换 |
| 我的页及本地账户 | `Sources/Coda/Features/Pages/Coda02LocalAccountView.swift` | 新增本地资料卡、头像、名称、签名编辑、本地收藏入口、已登录平台展示、下载/最近播放/设置入口和本地收藏导出 |
| 本地收藏列表 | `Sources/Coda/Features/Pages/Coda02LocalFavoritesView.swift` | 独立展示本地收藏歌曲，支持筛选、排序、播放全部及读取错误恢复 |
| 本地收藏专辑 | `Sources/Coda/Features/Pages/Coda02LocalAlbumFavoritesView.swift` | 独立展示本地收藏专辑、专辑详情跳转和移除操作 |
| 洛雪歌单导入/导出 | `Sources/Coda/Core/Storage/Coda02LXMCPlaylistArchive.swift`、`Sources/Coda/Features/Detail/PlaylistDetailView.swift`、`Sources/Coda/Features/Pages/Coda02LocalAccountView.swift` | 移植 LXMC gzip 编解码、平台/本地曲目解析、从歌单及我的页导入到本地收藏、从完整歌单导出 |
| 我的页照片流体背景 | `Sources/Coda/Features/Pages/Coda02LocalAccountView.swift`、`Sources/Coda/Features/Shared/Coda02ProfileFluidBackground.swift`、`Sources/Coda/Features/IOSMainWindow.swift`、`Sources/Coda/Features/MainWindow.swift` | 移植页面照片选择、主色提取、顶部照片渐隐、全局流体背景开关与动效 |

## 播放页与导航

| 清单项目 | Coda-09 改动位置 | 移植逻辑 |
|---|---|---|
| 播放手势和底部控件布局 | `Sources/Coda/Features/Player/NowPlayingArtworkGesture.swift`、`Sources/Coda/Features/Player/NowPlayingView.swift`、`Sources/Coda/Features/Player/PlayerBar.swift` | 移植封面点按/上滑/下滑/左右切歌手势、缩放透明度回弹和 Coda-02 五控件底部布局，保留 Coda-09 播放引擎 |
| 导航栏及导航栏上方播放控件 | `Sources/Coda/Features/GlassTabBar.swift`、`Sources/Coda/Features/IOSMainWindow.swift`、`Sources/Coda/Features/MainWindow.swift` | 保留 Coda-02 的 5 标签、滑动选择、玻璃胶囊、mini player 与上方播放控件样式、动画和交互 |
| iOS 26 与兼容 Tab | `Sources/Coda/Features/IOSMainWindow.swift` | 同时接入原生 iOS 26 Tab 和 iOS 16–25 自定义标签界面，保留现有 mini player、缩放及横屏底栏逻辑 |
| 全局动效 | `Sources/Coda/Features/Shared/Coda02ProfileFluidBackground.swift`、`Sources/Coda/Features/IOSMainWindow.swift`、`Sources/Coda/Features/MainWindow.swift`、Coda-09 现有动画令牌 | 统一页面流体背景、切换、淡入、弹簧和 reduced-motion 行为；保留 Coda-09 主干动效基础设施 |

## 功能

| 清单项目 | Coda-09 改动位置 | 移植逻辑 |
|---|---|---|
| 完整本地账户模块 | `Sources/Coda/Features/Pages/Coda02LocalAccountView.swift` | 本地资料持久化、头像相册选择、名称和签名编辑、平台账号管理入口、本地收藏导出 |
| 本地歌曲收藏存储 | `Sources/Coda/Core/Storage/Coda02LocalFavoritesStore.swift`、`Sources/Coda/Features/Shared/TrackList.swift` | 独立 JSON 本地存储；曲目菜单可添加或移除本地收藏；本地收藏页可播放可用曲目 |
| 本地专辑收藏存储 | `Sources/Coda/Core/Storage/Coda02LocalAlbumFavoritesStore.swift`、`Sources/Coda/Features/Pages/Coda02LocalAlbumFavoritesView.swift`、`Sources/Coda/Features/Detail/AlbumDetailView.swift` | 独立 JSON 本地存储；专辑详情菜单可收藏或取消收藏；收藏页可跳转详情并移除 |
| 本地曲目兼容 | `Sources/Coda/Core/Models/Track.swift` | 增加本地曲目 ID、身份键和 `isLocalOnly`，使 LXMC 未匹配曲目可持久化、展示和重新导出 |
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
| 歌单加载路由 | `Sources/Coda/Core/Storage/PlaylistContent.swift` | 详情和分片曲目加载显式按歌单所属平台进入作用域，避免聚合列表跳转后仍在当前平台加载 |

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
