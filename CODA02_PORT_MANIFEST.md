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
| 推荐页 | `Sources/Coda/Features/Home/AggregateHomeView.swift`、`Sources/Coda/Features/Home/AggregateHomeModel.swift`、`Sources/Coda/Core/Storage/AggregateMode.swift` | 按已接入平台的能力声明自动生成流体平台卡片；每日歌曲、连续推荐、推荐歌曲、相似歌曲/艺人、新碟、推荐歌手和歌曲类首页 feed 可显示，歌单、榜单和视频 feed 不进入推荐页 |
| 探索页 | `Sources/Coda/Features/Explore/Coda02ExploreView.swift`、`Sources/Coda/Features/Explore/AggregateExplore.swift` | 按已接入平台的首页歌单 feed、探索分类 tier 与排行榜能力自动生成卡片；推荐歌单、其他歌单和排行榜按平台实际提供项显示，额外歌单 feed、推荐歌手和雷达入口沿用同一卡片样式；不按平台名称硬编码、不显示关键词搜索栏 |
| 平台歌单分类 | `Sources/Coda/Features/Explore/ProviderPlaylistCategoriesView.swift`、`Sources/Coda/Features/Navigation.swift` | 显示平台声明的探索分类和首页歌单 feed；推荐歌单能力没有探索 feed 时，通过平台推荐歌单接口加载 |
| 搜索页 | `Sources/Coda/Features/Pages/SearchView.swift`、`Sources/Coda/Features/Coda02SearchHistory.swift` | 搜索前后始终展示聚合/单平台作用域与分类胶囊；仅在未输入时展示搜索历史，提交后只显示对应结果 |
| 音乐库页及横屏模式 | `Sources/Coda/Features/Pages/LibraryView.swift`、`Sources/Coda/Features/Pages/Coda02LibraryLandscapeView.swift`、`Sources/Coda/Features/Shared/ProfileDetailLayout.swift` | 移植收藏专辑 3D 横屏轮播、拖拽/辅助技术切换、指示器、流体背景和手机/ iPad 横屏切换 |
| 我的页及本地账户 | `Sources/Coda/Features/Pages/Coda02LocalAccountView.swift` | 新增本地资料卡、头像、名称、签名编辑、本地收藏入口、已登录平台展示、下载/最近播放/设置入口和本地收藏导出 |
| 本地收藏列表 | `Sources/Coda/Features/Pages/Coda02LocalFavoritesView.swift` | 独立展示本地收藏歌曲，支持筛选、排序、播放全部及读取错误恢复 |
| 本地收藏专辑 | `Sources/Coda/Features/Pages/Coda02LocalAlbumFavoritesView.swift` | 独立展示本地收藏专辑、专辑详情跳转和移除操作 |
| 洛雪歌单导入/导出 | `Sources/Coda/Core/Storage/Coda02LXMCPlaylistArchive.swift`、`Sources/Coda/Features/Detail/PlaylistDetailView.swift`、`Sources/Coda/Features/Pages/Coda02LocalAccountView.swift` | 移植 LXMC gzip 编解码、平台/本地曲目解析、从歌单及我的页导入到本地收藏、从完整歌单导出 |
| 我的页照片流体背景 | `Sources/Coda/Features/Pages/Coda02LocalAccountView.swift`、`Sources/Coda/Features/Shared/Coda02ProfileFluidBackground.swift`、`Sources/Coda/Features/IOSMainWindow.swift`、`Sources/Coda/Features/MainWindow.swift` | 移植页面照片选择、主色提取、顶部照片渐隐、全局流体背景开关与动效 |

## 播放页与导航

| 清单项目 | Coda-09 改动位置 | 移植逻辑 |
|---|---|---|
| 播放手势和底部控件布局 | `Sources/Coda/Features/Player/NowPlayingArtworkGesture.swift`、`Sources/Coda/Features/Player/NowPlayingView.swift`、`Sources/Coda/Features/Player/PlayerBar.swift` | 移植封面点按/上滑/下滑/左右切歌手势、缩放透明度回弹和 Coda-02 五控件底部布局，封面共享转场层限制在封面命中区域且位于播放控件下方，保留 Coda-09 播放引擎 |
| 播放页分栏底部位置 | `Sources/Coda/Features/Player/NowPlayingView.swift`、`Sources/Coda/Features/Player/NowPlayingSplitGeometry.swift` | 完整态只保留进度条与五控件，辅助栏只保留播放模式和待播放；去除分栏音量行并按 Coda-02 间距计算封面/控件高度 |
| 导航栏及导航栏上方播放控件 | `Sources/Coda/Features/GlassTabBar.swift`、`Sources/Coda/Features/Player/PlayerBar.swift`、`Sources/Coda/Features/IOSMainWindow.swift`、`Sources/Coda/Features/MainWindow.swift` | 保留 Coda-02 的 5 标签、滑动选择、玻璃胶囊；宽屏播放器复用胶囊式 dock 布局，封面使用共享 artwork transition source，实现进入/退出播放页缩放转场 |
| 音乐库竖屏账号头部 | `Sources/Coda/Features/Pages/Coda02LibraryAccountHeader.swift`、`Sources/Coda/Features/Pages/LibraryView.swift` | 独立移植 Coda-02 账号头像堆叠、横向滑动/点按切换、账号名称和快捷操作；沿用 Coda-09 登录、云盘和更多菜单路由 |
| 横屏左侧导航入口 | `Sources/Coda/Features/GlassTabBar.swift`、`Sources/Coda/Features/Navigation.swift`、`Sources/Coda/Features/SidebarView.swift`、`Sources/Coda/Features/MainWindow.swift` | 横屏快捷导航按“推荐、探索、搜索、音乐库”排列，探索使用独立目的地，不再复用搜索入口 |
| iOS 26 与兼容 Tab | `Sources/Coda/Features/IOSMainWindow.swift` | 同时接入原生 iOS 26 Tab 和 iOS 16–25 自定义标签界面，保留现有 mini player、缩放及横屏底栏逻辑 |
| 全局动效 | `Sources/Coda/Features/Shared/Coda02ProfileFluidBackground.swift`、`Sources/Coda/Features/Shared/Coda02PageBackgroundStyle.swift`、`Sources/Coda/Features/IOSMainWindow.swift`、`Sources/Coda/Features/MainWindow.swift`、Coda-09 现有动画令牌 | 页面根视图和滚动容器保持透明，由窗口背景提供纯色回退或流体背景，避免页面级纯色覆盖全局或自定义流体动效；统一切换、淡入、弹簧和 reduced-motion 行为 |

## 功能

| 清单项目 | Coda-09 改动位置 | 移植逻辑 |
|---|---|---|
| 完整本地账户模块 | `Sources/Coda/Features/Pages/Coda02LocalAccountView.swift` | 本地资料持久化、头像相册选择、名称和签名编辑、平台账号管理入口、本地收藏导出 |
| 本地歌曲收藏存储 | `Sources/Coda/Core/Storage/Coda02LocalFavoritesStore.swift`、`Sources/Coda/Features/Shared/TrackList.swift` | 独立 JSON 本地存储；曲目菜单可添加或移除本地收藏；本地收藏页可播放可用曲目 |
| 本地专辑收藏存储 | `Sources/Coda/Core/Storage/Coda02LocalAlbumFavoritesStore.swift`、`Sources/Coda/Features/Pages/Coda02LocalAlbumFavoritesView.swift`、`Sources/Coda/Features/Detail/AlbumDetailView.swift` | 独立 JSON 本地存储；专辑详情菜单可收藏或取消收藏；收藏页可跳转详情并移除 |
| 本地曲目兼容 | `Sources/Coda/Core/Models/Track.swift` | 增加本地曲目 ID、身份键和 `isLocalOnly`，使 LXMC 未匹配曲目可持久化、展示和重新导出 |
| Bilibili 插件平台 | `Plugins/bilibili/plugin.json`、`Plugins/bilibili/index.js`、`Plugins/bilibili.codaplugin`、`Sources/Coda/Features/Pages/Coda02BilibiliView.swift` | 按 Coda-09 插件格式实现 Bilibili 扫码登录、视频/UP 主搜索、分P连续播放与待播队列；推荐页、探索页和搜索页只展示插件平台能力，不在宿主内实现 API |
| 聚合搜索 | 原有 `SearchView.swift` 和 `Core/API/Shared/AggregateSearch.swift` 保持 Coda-09 模型 | 保留现有聚合搜索结果合并及失败平台提示 |
| 单平台搜索 | 原有 Coda-09 搜索作用域与 `SearchSession.platform` 保持不变 | 保持平台单独搜索作用域 |
| 分类搜索 | 原有 Coda-09 分类标签、结果分页和分类结果路由保持不变 | 保持综合、单曲、歌手、专辑、歌单分类能力 |
| 搜索历史 | `Sources/Coda/Features/Coda02SearchHistory.swift`、`Sources/Coda/Features/Pages/SearchView.swift` | 使用 `UserDefaults.search.history` 保存最近 10 条；提交或点击热词时记录；支持点击复用、单条删除和全部清空 |

## 插件

| 清单项目 | Coda-09 改动位置 | 移植逻辑 |
|---|---|---|
| MusicFree 插件兼容 | `Sources/Coda/Core/Plugins/ExternalPluginRuntime.swift`、`Sources/Coda/Core/Plugins/ExternalPluginStore.swift`、`Sources/Coda/Features/Pages/PluginManagementView.swift` | 独立保留 JavaScript 插件运行时、存储、导入、设置、搜索、播放和管理能力；接入 Coda-09 插件设置页入口 |
| MyGo Music 兼容 | 同上；另接入 `Sources/Coda/Features/Explore/Coda02ExploreView.swift` 和搜索作用域 | 独立保留插件脚本运行、账号/设置、社区仓库、搜索、媒体浏览、收藏、播放和流媒体能力 |
| 外部插件搜索 | `Sources/Coda/Features/Pages/ExternalPluginSongSearchView.swift`、`Sources/Coda/Features/Pages/ExternalPluginCatalogSearchView.swift`、`Sources/Coda/Features/Pages/SearchView.swift` | 新增插件作用域和插件聚合搜索展示；聚合和分类搜索仍走 Coda-09 原结果视图 |
| 外部插件浏览与详情 | `Sources/Coda/Features/Detail/ExternalPluginBrowseView.swift`、`Sources/Coda/Features/Detail/ExternalPluginMediaDetailView.swift` | 新增插件主页、分类浏览、专辑/歌单/歌手详情等独立页面，并接入 Coda-09 `Destination` |
| 外部插件平台注册 | `Sources/Coda/Core/Storage/AppPlatformRegistry.swift` | 将已启用的 MusicFree/MyGo 插件加入平台枚举供探索页、搜索作用域和插件入口识别 |
| 外部插件播放路由 | `Sources/Coda/Core/Models/Track.swift`、`Sources/Coda/Core/Player/AudioSources/AudioSource.swift`、`Sources/Coda/Core/Player/AudioSources/AudioSourceResolver.swift` | 在 Coda-09 曲目模型中保留外部插件引用；解析时优先按插件远端 ID 路由流媒体，不替换 Coda-09 播放引擎 |
| 插件兼容管理入口 | `Sources/Coda/Features/Pages/Plugins/PluginsView.swift` | 在现有 Coda-09 插件页中增加 MusicFree、MyGo 两个兼容插件管理入口 |
| 歌单加载路由 | `Sources/Coda/Core/Storage/PlaylistContent.swift` | 详情和分片曲目加载显式按歌单所属平台进入作用域，避免聚合列表跳转后仍在当前平台加载 |

## 已删除范围

- 已删除 Folia 模组系统、市场、清单、分类、ZIP 安装、启停、登录适配和插件页入口。
- 已删除对应 Folia 移植清单、CHANGELOG 条目和自检约束；Coda-09 不再包含 Folia 模组功能。

## 修复成功实现逻辑（合并参考）

| 修复项 | 根因 | 成功实现逻辑 | 关键文件 | 合并注意 |
|---|---|---|---|---|
| 页面流体动效切页闪现/消失 | 页面根视图仍绘制不透明背景，覆盖全局流体层；嵌套页面的默认底色也会盖住自定义流体背景 | `Coda02PageBackgroundStyle` 始终将页面根视图设为透明并隐藏滚动容器背景；无自定义背景时由窗口层绘制原有纯色回退，启用流体背景时由窗口层或页面自定义背景露出；五个主页面统一应用该 modifier | `Sources/Coda/Features/Shared/Coda02PageBackgroundStyle.swift`、`Home/AggregateHomeView.swift`、`Explore/Coda02ExploreView.swift`、`Pages/SearchView.swift`、`Pages/LibraryView.swift`、`Pages/Coda02LocalAccountView.swift` | 合并时不要把页面级 `.background` 与根级流体背景同时设为不透明；保留 `CUSTOM: coda02-port` |
| 推荐页与探索页职责混杂 | 推荐卡片混入歌单、榜单和视频 feed 入口，部分歌单 feed 只在推荐页可达；未声明能力的平台快捷入口可能触发不支持操作 | 推荐页按 capability 与歌曲 feed layout 自动显示非歌单功能；探索页按 playlist feed、ExploreShelf tier、toplists 等声明生成推荐歌单、其他歌单和榜单入口；首页额外歌单 feed 也能从“其他歌单”进入 | `Sources/Coda/Features/Home/AggregateHomeView.swift`、`Sources/Coda/Features/Home/AggregateHomeModel.swift`、`Sources/Coda/Core/Storage/AggregateMode.swift`、`Sources/Coda/Features/Explore/Coda02ExploreView.swift`、`Sources/Coda/Features/Explore/ProviderPlaylistCategoriesView.swift` | 保留能力过滤和真实 feed 路由；禁止以平台名称分支生成卡片或把歌单类功能放回推荐页 |
| 音乐库样式未迁移 | Coda-09 缺少 Coda-02 横屏收藏专辑轮播与页面背景接入 | 新增独立 `Coda02LibraryLandscapeView`，按收藏专辑做 3D 轮播、拖拽、指示器和辅助功能切换；`LibraryView` 根据手机横屏或 iPad 横向切换，并将流体调色传给页面背景 | `Sources/Coda/Features/Pages/Coda02LibraryLandscapeView.swift`、`Pages/LibraryView.swift`、`Shared/ProfileDetailLayout.swift` | 保留 `AggregateCollections` 数据源；不要复制 Coda-02 的旧平台 API |
| 搜索前后界面重复/分类缺失 | 分类 Picker 被放在“有搜索词”分支，搜索历史与结果分支关系不清晰 | 将作用域胶囊和分类胶囊移到查询分支之外，始终显示；只有查询为空时显示历史，查询非空时只显示对应结果；分类选择写入 `SearchViewModel.tab`，结果视图按 tab 分页加载 | `Sources/Coda/Features/Pages/SearchView.swift` | 合并时保持 `SearchViewModel` 和 `SearchSession` 的现有接口，避免把历史与结果并列渲染 |
| Explore 标题与插件参数编译错误 | Coda-09 的 `HomeDiscoverySlot` 无 `title`，插件函数参数名不匹配 | 推荐标题通过 `provider.homeTitle(for:)` 获取；插件入口调用使用 `name:` 标签；推荐槽位通过 `provider.showsSongRows(_:)` 判断 | `Sources/Coda/Features/Explore/Coda02ExploreView.swift` | 若上游调整 home feed API，优先使用 `homeFeedBlock`/`homeTitle`，不要回退到 slot.rawValue 作为 UI 标题 |
| LXMC 时长解析编译错误 | `Int.init` 无法从 `Substring` 推导，连续 reduce 触发类型检查超时 | 使用显式 `Int(value)` 解析分段，并拆分 `leadingSeconds` 与最终秒数计算 | `Sources/Coda/Core/Storage/Coda02LXMCPlaylistArchive.swift` | 保持 2/3 段时长兼容和毫秒上限校验，不使用隐式构造器引用 |
| MusicFree 名称不统一 | 页面仍保留 `nusucfree / MusicFree` 旧名称 | 统一为 `MusicFree 插件`，其余内部类型、函数与存储名保持 `musicFree` 以兼容现有数据 | `Sources/Coda/Features/Pages/Plugins/PluginsView.swift`、`CODA02_PORT_MANIFEST.md` | 不重命名持久化 key 或枚举 rawValue；只改用户可见文案 |
| Bilibili 搜索结果误用其他音源 | 外部插件曲目进入通用平台竞速，可能命中网易云/QQ/自定义音源 | 在 `ExternalPluginTrackReference` 增加 `isBilibili`；候选构造对 Bilibili 外部曲目只返回对应插件源；自动/官方/自定义模式均禁止自己的平台与其他平台参与，失败时直接返回插件源错误 | `Sources/Coda/Core/Plugins/ExternalPluginStore.swift`、`Core/Player/AudioSources/AudioSourceResolver.swift`、`Core/Player/PlaybackSourceResolver.swift` | 判断依赖 `sourceName` 的 `bilibili/哔哩哔哩/B站`；合并时不要改为按 pluginID 猜测 |
| 歌单加载失败 | 聚合歌单跳转后仍可能在当前平台作用域读取详情 | 默认详情与分片曲目 loader 先由 `AccountStore.provider(for:)` 确定所属平台，再进入 `MusicProviderContext.scope` | `Sources/Coda/Core/Storage/PlaylistContent.swift` | 测试注入 loader 的调用签名不可变；仅修改默认 loader |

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

## 自检约束

后续合并与重构必须执行 [`自检约束.md`](./自检约束.md)，其中记录了已修复错误的强制实现和回归检查。
