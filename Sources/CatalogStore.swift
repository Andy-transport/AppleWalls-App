import Foundation
import Combine

final class CatalogStore: ObservableObject {
    @Published var catalog: Catalog
    @Published var favorites: [FavoriteRecord]
    @Published var lastRefreshText: String = ""

    private var collectionIndex: [String: Int] = [:]
    private var categoryIndex: [String: Int] = [:]
    private let cacheURL: URL
    private let favoritesKey = "applewalls.favorites.v1"

    private static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    // MARK: - 初始化

    init() {
        let fm = FileManager.default
        let support = (try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? fm.temporaryDirectory
        let dir = support.appendingPathComponent("AppleWalls", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        cacheURL = dir.appendingPathComponent("catalog_cache.json")

        var loaded: Catalog?
        // 优先读取上次实时刷新缓存
        if let data = try? Data(contentsOf: cacheURL),
           let cached = try? JSONDecoder().decode(Catalog.self, from: data),
           !cached.collections.isEmpty {
            loaded = cached
        }
        // 兜底：App Bundle 内置离线目录
        if loaded == nil, let url = Bundle.main.url(forResource: "catalog", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let bundled = try? JSONDecoder().decode(Catalog.self, from: data) {
            loaded = bundled
        }
        if loaded == nil {
            loaded = Catalog(generatedAt: "", source: "https://applewalls.com/zh", locale: "zh", notice: nil, categories: [], latest: [], collections: [])
        }
        catalog = loaded ?? Catalog(generatedAt: "", source: "https://applewalls.com/zh", locale: "zh", notice: nil, categories: [], latest: [], collections: [])

        if let data = UserDefaults.standard.data(forKey: favoritesKey),
           let decoded = try? JSONDecoder().decode([FavoriteRecord].self, from: data) {
            favorites = decoded
        } else {
            favorites = []
        }

        rebuildIndexes()
        updateRefreshText()
    }

    private func rebuildIndexes() {
        collectionIndex.removeAll()
        for (i, c) in catalog.collections.enumerated() {
            collectionIndex[c.slug] = i
        }
        categoryIndex.removeAll()
        for (i, c) in catalog.categories.enumerated() {
            categoryIndex[c.id] = i
        }
    }

    private func updateRefreshText() {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "yyyy-MM-dd HH:mm"
        lastRefreshText = "目录快照：\(catalog.generatedAt.replacingOccurrences(of: "T", with: " ").prefix(16))"
    }

    // MARK: - 基础查询

    func category(id: String) -> WallCategory? {
        guard let i = categoryIndex[id], i < catalog.categories.count else { return nil }
        return catalog.categories[i]
    }

    func collection(slug: String) -> WallpaperCollection? {
        guard let i = collectionIndex[slug], i < catalog.collections.count else { return nil }
        return catalog.collections[i]
    }

    func collections(in category: WallCategory) -> [WallpaperCollection] {
        category.collectionPaths.compactMap { collection(slug: Self.slug(fromPath: $0)) }
    }

    var latestCollections: [WallpaperCollection] {
        let mapped = catalog.latest.compactMap { collection(slug: $0) }
        if !mapped.isEmpty { return mapped }
        return catalog.collections.sorted { $0.updated > $1.updated }
    }

    var totalWallpaperCount: Int {
        catalog.collections.reduce(0) { $0 + $1.wallpapers.count }
    }

    static func slug(fromPath path: String) -> String {
        return path.replacingOccurrences(of: "/zh/wallpapers/", with: "")
    }

    // MARK: - 收藏

    func isFavorite(_ wallpaperID: String) -> Bool {
        favorites.contains { $0.id == wallpaperID }
    }

    func toggleFavorite(wallpaper: Wallpaper, collection: WallpaperCollection?) {
        if let i = favorites.firstIndex(where: { $0.id == wallpaper.id }) {
            favorites.remove(at: i)
        } else {
            let record = FavoriteRecord(wallpaper: wallpaper, collection: collection)
            favorites.insert(record, at: 0)
        }
        persistFavorites()
    }

    func removeFavorite(id: String) {
        favorites.removeAll { $0.id == id }
        persistFavorites()
    }

    private func persistFavorites() {
        if let data = try? JSONEncoder().encode(favorites) {
            UserDefaults.standard.set(data, forKey: favoritesKey)
        }
    }

    private func persistCatalog() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = []
        if let data = try? encoder.encode(catalog) {
            try? data.write(to: cacheURL, options: .atomic)
        }
    }

    // MARK: - 搜索

    func searchCollections(_ rawQuery: String) -> [WallpaperCollection] {
        let tokens = Self.tokens(rawQuery)
        guard !tokens.isEmpty else { return [] }
        return catalog.collections.filter { c in
            let haystack = [
                c.title, c.slug, c.summary, c.kind,
                c.categoryNames.joined(separator: " "),
                c.formats.joined(separator: " "),
                c.resolutions.joined(separator: " ")
            ].joined(separator: " ").lowercased()
            return tokens.allSatisfy { haystack.contains($0) }
        }
    }

    func searchWallpapers(_ rawQuery: String, limit: Int = 90) -> [(wallpaper: Wallpaper, collection: WallpaperCollection)] {
        let tokens = Self.tokens(rawQuery)
        guard !tokens.isEmpty else { return [] }
        var results: [(Wallpaper, WallpaperCollection)] = []
        for c in catalog.collections {
            let colText = (c.title + " " + c.categoryNames.joined(separator: " ")).lowercased()
            for w in c.wallpapers {
                let text = (w.title + " " + w.resolution + " " + w.format + " " + w.size + " " + colText).lowercased()
                if tokens.allSatisfy({ text.contains($0) }) {
                    results.append((w, c))
                    if results.count >= limit { return results }
                }
            }
        }
        return results
    }

    static func tokens(_ rawQuery: String) -> [String] {
        rawQuery.lowercased()
            .split(whereSeparator: { $0 == " " || $0 == "　" || $0 == "," || $0 == "，" })
            .map { String($0) }
            .filter { !$0.isEmpty }
    }

    // MARK: - 实时刷新

    private static func fetchHTML(_ url: URL) async throws -> String {
        var request = URLRequest(url: url, timeoutInterval: 25)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    /// 下拉刷新首页：重新解析首页「最新」合集排序与卡片元数据
    @MainActor
    func refreshHome() async -> Bool {
        guard let url = URL(string: "https://applewalls.com/zh") else { return false }
        do {
            let html = try await Self.fetchHTML(url)
            let parsed = HTMLParser.parseHome(html)
            guard !parsed.latest.isEmpty || !parsed.cards.isEmpty else { return false }
            self.mergeHome(parsed)
            self.persistCatalog()
            self.updateRefreshText()
            return true
        } catch {
            return false
        }
    }

    /// 刷新某个分类页：重新解析该分类下的合集卡片
    @MainActor
    func refreshCategory(_ categoryID: String) async -> Bool {
        guard let category = self.category(id: categoryID), let url = URL(string: category.url) else { return false }
        do {
            let html = try await Self.fetchHTML(url)
            let cards = HTMLParser.parseCategory(html)
            guard !cards.isEmpty else { return false }
            self.mergeCategoryCards(cards, categoryID: categoryID)
            self.persistCatalog()
            self.updateRefreshText()
            return true
        } catch {
            return false
        }
    }

    /// 刷新合集详情：重新解析合集页的壁纸列表
    @MainActor
    func refreshCollection(slug: String) async -> WallpaperCollection? {
        guard let existing = collection(slug: slug), let url = URL(string: existing.url) else { return nil }
        do {
            let html = try await Self.fetchHTML(url)
            let parsed = HTMLParser.parseCollection(html)
            if parsed.wallpapers.isEmpty { return nil }
            guard let i = self.collectionIndex[slug], i < self.catalog.collections.count else { return nil }
            var c = self.catalog.collections[i]
            if !parsed.title.isEmpty { c.title = parsed.title }
            if !parsed.summary.isEmpty { c.summary = parsed.summary }
            if !parsed.updated.isEmpty { c.updated = parsed.updated }
            if !parsed.countText.isEmpty { c.countText = parsed.countText }
            if !parsed.formats.isEmpty { c.formats = parsed.formats }
            if !parsed.resolutions.isEmpty { c.resolutions = parsed.resolutions }
            if !parsed.badges.isEmpty { c.badges = parsed.badges }
            c.wallpapers = parsed.wallpapers
            self.catalog.collections[i] = c
            self.persistCatalog()
            self.updateRefreshText()
            return c
        } catch {
            return nil
        }
    }

    // MARK: - 合并逻辑

    private func mergeHome(_ parsed: ParsedHome) {
        let knownCategories = Dictionary(uniqueKeysWithValues: catalog.categories.map { ($0.id, $0) })

        // 先更新首页卡片元数据
        for (path, card) in parsed.cards {
            let slug = Self.slug(fromPath: path)
            if let i = collectionIndex[slug] {
                var c = catalog.collections[i]
                if !card.title.isEmpty { c.title = card.title }
                if !card.cover.isEmpty { c.coverURL = card.cover }
                if !card.updated.isEmpty { c.updated = card.updated }
                if !card.countText.isEmpty { c.countText = card.countText }
                catalog.collections[i] = c
            }
        }

        // 再处理「最新」排序，补全目录中缺失的新合集
        var newLatest: [String] = []
        for item in parsed.latest {
            let slug = Self.slug(fromPath: item.path)
            if collectionIndex[slug] == nil {
                let card = parsed.cards[item.path]
                var c = WallpaperCollection.placeholder(path: item.path, title: card?.title ?? item.title, cover: card?.cover ?? "")
                if let card = card {
                    c.updated = card.updated
                    c.countText = card.countText
                }
                let prefix = slug.components(separatedBy: "/").first ?? ""
                if let cat = knownCategories[prefix] {
                    c.categoryIds = [cat.id]
                    c.categoryNames = [cat.name]
                    if let ci = categoryIndex[cat.id], !catalog.categories[ci].collectionPaths.contains(item.path) {
                        catalog.categories[ci].collectionPaths.append(item.path)
                    }
                }
                catalog.collections.append(c)
                collectionIndex[slug] = catalog.collections.count - 1
            }
            if !newLatest.contains(slug) { newLatest.append(slug) }
        }
        if !newLatest.isEmpty {
            catalog.latest = newLatest
        }
    }

    private func mergeCategoryCards(_ cards: [CategoryCard], categoryID: String) {
        guard let ci = categoryIndex[categoryID] else { return }
        let category = catalog.categories[ci]
        var orderedPaths: [String] = []
        for card in cards {
            let slug = Self.slug(fromPath: card.path)
            if collectionIndex[slug] == nil {
                var c = WallpaperCollection.placeholder(path: card.path, title: card.title, cover: card.cover, categoryId: category.id, categoryName: category.name)
                c.kind = card.kind
                c.updated = card.updated
                catalog.collections.append(c)
                collectionIndex[slug] = catalog.collections.count - 1
            } else if let i = collectionIndex[slug] {
                var c = catalog.collections[i]
                if !card.title.isEmpty { c.title = card.title }
                if !card.kind.isEmpty { c.kind = card.kind }
                if !card.updated.isEmpty { c.updated = card.updated }
                if !card.cover.isEmpty { c.coverURL = card.cover }
                if !c.categoryIds.contains(category.id) {
                    c.categoryIds.append(category.id)
                    c.categoryNames.append(category.name)
                }
                catalog.collections[i] = c
            }
            if !orderedPaths.contains(card.path) { orderedPaths.append(card.path) }
        }
        if !orderedPaths.isEmpty {
            catalog.categories[ci].collectionPaths = orderedPaths
        }
    }
}
