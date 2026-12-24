import SwiftUI

@main
struct AppleWallsApp: App {
    @StateObject private var store = CatalogStore()

    init() {
        let cache = URLCache(
            memoryCapacity: 64 * 1024 * 1024,
            diskCapacity: 512 * 1024 * 1024,
            diskPath: "applewalls-image-cache"
        )
        URLCache.shared = cache
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .tint(Theme.accent)
        }
    }
}

struct RootTabView: View {
    @EnvironmentObject private var store: CatalogStore

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("首页", systemImage: "sparkles") }

            CategoriesView()
                .tabItem { Label("分类", systemImage: "square.grid.2x2.fill") }

            SearchView()
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }

            FavoritesView()
                .tabItem { Label("收藏", systemImage: "heart.fill") }
        }
    }
}
