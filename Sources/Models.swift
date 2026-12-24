import Foundation
import CoreGraphics

// MARK: - 目录数据模型（对应 Resources/catalog.json）

struct Catalog: Codable {
    var generatedAt: String
    var source: String
    var locale: String?
    var notice: String?
    var categories: [WallCategory]
    var latest: [String]
    var collections: [WallpaperCollection]
}

struct WallCategory: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var icon: String
    var path: String
    var url: String
    var collectionPaths: [String]
}

struct WallpaperCollection: Codable, Identifiable, Hashable {
    var id: String { slug }
    var path: String
    var slug: String
    var url: String
    var title: String
    var kind: String
    var updated: String
    var coverURL: String
    var categoryIds: [String]
    var categoryNames: [String]
    var summary: String
    var countText: String
    var formats: [String]
    var resolutions: [String]
    var badges: [String]
    var wallpapers: [Wallpaper]

    enum CodingKeys: String, CodingKey {
        case path, slug, url, title, kind, updated, coverURL
        case categoryIds, categoryNames
        case summary = "description"
        case countText, formats, resolutions, badges, wallpapers
    }

    static func placeholder(path: String, title: String, cover: String = "", categoryId: String = "", categoryName: String = "") -> WallpaperCollection {
        let slug = path.replacingOccurrences(of: "/zh/wallpapers/", with: "")
        return WallpaperCollection(
            path: path,
            slug: slug,
            url: "https://applewalls.com" + path,
            title: title.isEmpty ? slug : title,
            kind: "合集",
            updated: "",
            coverURL: cover,
            categoryIds: categoryId.isEmpty ? [] : [categoryId],
            categoryNames: categoryName.isEmpty ? [] : [categoryName],
            summary: "",
            countText: "",
            formats: [],
            resolutions: [],
            badges: [],
            wallpapers: []
        )
    }

    /// 展示用副标题：优先简介，没有时用计数与格式
    var subtitleLine: String {
        if !summary.isEmpty { return summary }
        var bits: [String] = []
        if !countText.isEmpty { bits.append(countText) }
        if !formats.isEmpty { bits.append(formats.joined(separator: " / ")) }
        if !resolutions.isEmpty { bits.append("原图 " + resolutions.prefix(2).joined(separator: "、")) }
        return bits.joined(separator: " · ")
    }
}

struct Wallpaper: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var resolution: String
    var width: Int
    var height: Int
    var format: String
    var size: String
    var mediaType: String
    var detailPath: String
    var detailURL: String
    var previewURL: String
    var previewSmallURL: String
    var largePreviewURL: String
    var detailOgImage: String

    var isLive: Bool { mediaType == "video" || format.uppercased() == "MP4" }

    var thumbnailURL: URL? {
        if !previewSmallURL.isEmpty { return URL(string: previewSmallURL) }
        if !previewURL.isEmpty { return URL(string: previewURL) }
        return URL(string: largePreviewURL)
    }

    var gridURL: URL? {
        if !previewURL.isEmpty { return URL(string: previewURL) }
        if !previewSmallURL.isEmpty { return URL(string: previewSmallURL) }
        return URL(string: largePreviewURL)
    }

    var bestPreviewURL: URL? {
        if !largePreviewURL.isEmpty, let u = URL(string: largePreviewURL) { return u }
        if !previewURL.isEmpty, let u = URL(string: previewURL) { return u }
        return URL(string: previewSmallURL)
    }

    /// 原图下载页（详情页）；没有独立详情页时退回合集页
    var downloadPageURL: URL? {
        if !detailURL.isEmpty, let u = URL(string: detailURL) { return u }
        return nil
    }

    var aspectRatio: CGFloat {
        if width > 0, height > 0 { return CGFloat(width) / CGFloat(height) }
        return 9.0 / 16.0
    }
}

// MARK: - 收藏记录（UserDefaults 持久化）

struct FavoriteRecord: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var resolution: String
    var width: Int
    var height: Int
    var format: String
    var size: String
    var mediaType: String
    var previewURL: String
    var previewSmallURL: String
    var largePreviewURL: String
    var detailURL: String
    var collectionSlug: String
    var collectionTitle: String
    var collectionPath: String
    var collectionURL: String
    var savedAt: Date

    var wallpaper: Wallpaper {
        Wallpaper(
            id: id,
            title: title,
            resolution: resolution,
            width: width,
            height: height,
            format: format,
            size: size,
            mediaType: mediaType,
            detailPath: "",
            detailURL: detailURL,
            previewURL: previewURL,
            previewSmallURL: previewSmallURL,
            largePreviewURL: largePreviewURL,
            detailOgImage: ""
        )
    }

    var gridURL: URL? {
        URL(string: previewURL.isEmpty ? (previewSmallURL.isEmpty ? largePreviewURL : previewSmallURL) : previewURL)
    }

    init(wallpaper: Wallpaper, collection: WallpaperCollection?) {
        self.id = wallpaper.id
        self.title = wallpaper.title
        self.resolution = wallpaper.resolution
        self.width = wallpaper.width
        self.height = wallpaper.height
        self.format = wallpaper.format
        self.size = wallpaper.size
        self.mediaType = wallpaper.mediaType
        self.previewURL = wallpaper.previewURL
        self.previewSmallURL = wallpaper.previewSmallURL
        self.largePreviewURL = wallpaper.largePreviewURL
        self.detailURL = wallpaper.detailURL
        self.collectionSlug = collection?.slug ?? ""
        self.collectionTitle = collection?.title ?? ""
        self.collectionPath = collection?.path ?? ""
        self.collectionURL = collection?.url ?? ""
        self.savedAt = Date()
    }
}

// MARK: - 实时刷新时解析出的中间结构

struct ParsedHome {
    var latest: [(path: String, title: String)]
    var cards: [String: HomeCard]
}

struct HomeCard {
    var path: String
    var title: String
    var cover: String
    var updated: String
    var countText: String
}

struct CategoryCard {
    var path: String
    var title: String
    var kind: String
    var updated: String
    var cover: String
}
