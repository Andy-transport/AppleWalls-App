import SwiftUI

struct CategoriesView: View {
    @EnvironmentObject private var store: CatalogStore

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ForEach(store.catalog.categories) { cat in
                        NavigationLink(destination: CategoryDetailView(category: cat)) {
                            categoryTile(cat)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("分类")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func categoryTile(_ cat: WallCategory) -> some View {
        let cols = store.collections(in: cat)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: cat.icon)
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .foregroundStyle(Theme.accent)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.secondary.opacity(0.6))
            }
            Text(cat.name)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text("\(cols.count) 个合集")
                .font(.caption)
                .foregroundStyle(.secondary)

            if let first = cols.first, !first.coverURL.isEmpty {
                RemoteImage(url: URL(string: first.coverURL), contentMode: .fill)
                    .frame(maxWidth: .infinity)
                    .frame(height: 76)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.black.opacity(0.04), lineWidth: 0.5)
        )
    }
}

struct CategoryDetailView: View {
    @EnvironmentObject private var store: CatalogStore
    @State private var category: WallCategory
    @State private var showRefreshError = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    init(category: WallCategory) {
        _category = State(initialValue: category)
    }

    private var collections: [WallpaperCollection] {
        store.collections(in: category)
    }

    var body: some View {
        ScrollView {
            if collections.isEmpty {
                ContentUnavailableView("暂无合集", systemImage: "photo.on.rectangle", description: Text("下拉刷新试试，或检查网络连接。"))
                    .padding(.top, 80)
            } else {
                LazyVGrid(columns: gridColumns, spacing: 18) {
                    ForEach(collections) { c in
                        NavigationLink(destination: CollectionDetailView(collection: c)) {
                            CollectionCardView(collection: c)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.large)
        .refreshable {
            let ok = await store.refreshCategory(category.id)
            await MainActor.run {
                if ok, let updated = store.category(id: category.id) {
                    category = updated
                } else {
                    showRefreshError = true
                }
            }
        }
        .alert("刷新失败", isPresented: $showRefreshError) {
            Button("好", role: .cancel) {}
        } message: {
            Text("无法从 AppleWalls 获取该分类的最新列表，已保留当前内容。")
        }
    }
}
