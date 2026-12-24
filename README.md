# AppleWalls（AppleWalls-App）

纯原生 **SwiftUI（iOS 17+，零 WebView）** 的 AppleWalls 壁纸目录浏览 App，用于个人侧载预览与收藏。内置离线目录索引（16 个分类、193 个合集、1236 条壁纸条目），启动即可秒开；同时支持下拉实时解析 AppleWalls 公开页面，刷新最新合集与壁纸列表。

> **合规声明**
> - 仅限个人侧载使用，**请勿直接提交 App Store**。
> - 本仓库与编译出的 App **不包含任何壁纸原图**（也不打包任何 Apple 官方 Logo / 壁纸图片）。
> - App 仅访问 AppleWalls 公开目录页面与 `static.applewalls.com` 上的**压缩预览图**；预览图可保存到相册或分享。
> - 「打开原图下载页」直接通过系统浏览器跳转 AppleWalls 对应详情页，**不调用** `robots.txt` 中禁止的 `/api/v1/download` 接口，也不做 WebView 套壳。
> - Apple、iPhone、iPad、Mac、iOS、macOS 为 Apple Inc. 的商标；本项目为独立个人项目，与 Apple Inc. 及 AppleWalls 官方无关联。

## 功能

1. **首页（Explore）**
   - 渐变 Hero 卡片展示分类 / 合集 / 壁纸条目统计；
   - 横向分类入口（iPhone、iPad、Mac、动态壁纸、iOS、iPadOS、macOS、Apple Home、CarPlay、Apple Store、Pride、特别版、WWDC、新年、发布会邀请函等 16 个分类）；
   - 「最新收录」合集网格（排序来自 AppleWalls `/zh` 首页内嵌 ItemList），以及 iPhone / iPad / Mac / 动态壁纸 / iOS / macOS 等精选分类横向滑动合集；
   - 下拉实时刷新：重新请求 `https://applewalls.com/zh`，解析首页最新合集排序与封面、日期、数量等元数据。
2. **分类 Tab**：全部 16 个分类的卡片式入口，进入分类详情后可下拉刷新该分类页解析最新合集列表。
3. **合集详情页**
   - 标题、简介、日期、数量、格式 / 原图分辨率 / 标签等元信息，以及跳转官网合集的链接；
   - 自适应网格（`LazyVGrid`，最小 150pt）展示合集内壁纸，每张卡片显示压缩预览图、格式角标、原图分辨率与文件大小角标、动态壁纸播放标记；
   - 下拉实时刷新：重新请求合集页并解析 `<article data-source-area="wallpaper_grid|upcoming_concept">` 卡片列表。
4. **全屏预览 / 详情页**
   - 黑色沉浸背景 + 双指捏合缩放（1x–5x）、双击放大 / 复原、放大后拖动查看，右下角显示当前倍率；
   - 展示标题、所属合集、原图尺寸、文件大小、格式、静态 / 动态类型；
   - **保存预览图到相册**（`NSPhotoLibraryAddUsageDescription`，仅申请「添加照片」权限，保存压缩预览图）；
   - **分享**（`UIActivityViewController`，分享预览图与官网详情链接）；
   - **原图下载页**（`openURL` 跳转 AppleWalls 详情页；无独立详情页时退回合集页）；
   - **收藏 / 取消收藏**（`UserDefaults` 持久化，右上角心形）。
5. **搜索 Tab**：`searchable` 实时搜索，按机型 / 合集名 / 关键词 / 分辨率 / 格式过滤，分组展示合集结果与壁纸网格结果；空查询时展示热门关键词与全部分类入口。
6. **收藏 Tab**：独立收藏页，自适应网格展示已收藏壁纸，支持一键取消收藏与长按菜单。

## 架构

```
AppleWalls-App/
├── project.yml                      # XcodeGen 工程定义（iOS 17.0+，无第三方依赖）
├── Sources/
│   ├── AppleWallsApp.swift          # App 入口、URLCache 配置、4 Tab 根视图
│   ├── Models.swift                 # Catalog / WallCategory / WallpaperCollection / Wallpaper / FavoriteRecord
│   ├── CatalogStore.swift           # 离线目录加载、缓存持久化、收藏、搜索、实时刷新合并逻辑
│   ├── HTMLParser.swift             # 用 NSRegularExpression 解析首页 / 分类页 / 合集页 HTML 与 JSON-LD
│   ├── Theme.swift                  # 配色与渐变
│   ├── Components.swift             # RemoteImage（AsyncImage）、合集卡片、壁纸卡片、分享面板等
│   ├── HomeView.swift               # 首页（Explore）与最新合集列表
│   ├── CategoriesView.swift         # 分类 Tab 与分类详情页
│   ├── CollectionDetailView.swift   # 合集详情页（自适应网格 + 下拉实时刷新）
│   ├── WallpaperDetailView.swift    # 全屏缩放预览、保存预览图、分享、打开原图下载页、收藏
│   ├── SearchView.swift             # 搜索 Tab
│   └── FavoritesView.swift          # 收藏 Tab
├── Resources/
│   ├── catalog.json                 # 离线兜底目录索引（脚本抓取的公开元数据 + 压缩预览图 URL）
│   └── Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png  # 原创渐变多层画框图标
├── scripts/
│   ├── fetch_catalog.py             # 目录抓取脚本（仅公开 HTML + 预览图地址）
│   └── make_icon.py                 # 用 Pillow 生成 1024×1024 原创图标
└── .github/workflows/build-ipa.yml  # GitHub Actions：XcodeGen + xcodebuild 未签名 IPA
```

### 数据流

- **离线优先**：`Bundle` 内 `catalog.json` 在启动时同步解码（约 1 MB，毫秒级），无网络也可完整浏览全部合集与壁纸条目。
- **实时刷新**：`URLSession` 请求 AppleWalls 公开页面，`HTMLParser` 解析 HTML 卡片与 JSON-LD `ImageGallery`；合并后的目录写入 `Application Support/AppleWalls/catalog_cache.json`，下次启动优先使用。
- **图片加载**：列表使用 `AsyncImage` 加载 `static.applewalls.com` 的 `responsive/*-320.webp` / `*-700.webp` 压缩预览图；全屏预览优先使用合集 JSON-LD 中的 `preview/*.webp`（如有），否则用 `-700.webp`。`URLCache` 配置为 64 MB 内存 / 512 MB 磁盘。

### 内置索引数据（抓取快照）

- 分类：**16** 个
- 合集：**193** 个（其中 183 个「合集」、10 个「概念」）
- 壁纸条目：**1236** 条（静态图片 1154 条：PNG 737、JPEG 417；动态壁纸 MP4 82 条）
- 首页「最新」排序：**42** 个合集
- 预览图可访问性：`scripts/verify_previews.py` 对 3 类预览图字段共 **1544** 个不重复 URL 逐个 HEAD 检查，**1544 / 1544 返回 HTTP 200**（2026-12-24，结果见 `scripts/preview_verification.json`）

## 图标

`Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png` 由 `scripts/make_icon.py` 用 Pillow 程序化生成：深靛蓝渐变背景 + 三张倾斜叠放的渐变色卡（紫粉日落山峦、青蓝、橙红），纯几何原创设计，**不含任何 Apple 官方 Logo**。

## 本地构建

需要 macOS + Xcode（iOS 17 SDK 及以上）与 [XcodeGen](https://github.com/yonaskolb/XcodeGen)：

```bash
xcodegen generate
xcodebuild -project AppleWalls.xcodeproj -scheme AppleWalls \
  -configuration Release -sdk iphoneos -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
```

GitHub Actions 会在 `main` 分支推送或手动触发时自动编译未签名 `.ipa`（见 `.github/workflows/build-ipa.yml`），产物名 `AppleWalls-App.ipa`。

## 更新内置目录（可选）

```bash
python3 scripts/fetch_catalog.py   # 重新抓取公开目录，生成 Resources/catalog.json
python3 scripts/make_icon.py       # 重新生成图标
```

## 应用信息

- 名称：`AppleWalls`
- Bundle ID：`com.andy.applewallsapp`
- 版本：`1.0 (1)`
- 最低系统：iOS 17.0
- 支持设备：iPhone / iPad
