import SwiftUI

private struct WallpaperHit: Identifiable {
    let wallpaper: Wallpaper
    let collection: WallpaperCollection
    var id: String { wallpaper.id + "|" + collection.slug }
}

struct SearchView: View {
    @EnvironmentObject private var store: CatalogStore
    @State private var query = ""

    private let keywords = ["iPhone 18 Pro", "iPhone 17", "iPad", "Mac", "iOS 27", "WWDC", "CarPlay", "动态壁纸", "4K"]

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var collectionResults: [WallpaperCollection] {
        store.searchCollections(trimmedQuery)
    }

    private var wallpaperHits: [WallpaperHit] {
        store.searchWallpapers(trimmedQuery).map { WallpaperHit(wallpaper: $0.wallpaper, collection: $0.collection) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if trimmedQuery.isEmpty {
                    suggestionsView
                } else {
                    resultsView
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("搜索")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "机型、合集名或关键词")
        }
    }

    // MARK: - 结果

    @ViewBuilder
    private var resultsView: some View {
        let cols = collectionResults
        let hits = wallpaperHits

        if cols.isEmpty && hits.isEmpty {
            ContentUnavailableView.search(text: trimmedQuery)
                .padding(.top, 60)
        } else {
            LazyVStack(alignment: .leading, spacing: 22) {
                if !cols.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("合集 · \(cols.count)")
                            .font(.headline)
                            .padding(.horizontal, 16)

                        ForEach(Array(cols.prefix(20))) { c in
                            NavigationLink(destination: CollectionDetailView(collection: c)) {
                                collectionRow(c)
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, 16)
                        }
                    }
                }

                if !hits.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("壁纸 · \(hits.count)")
                            .font(.headline)
                            .padding(.horizontal, 16)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 10, alignment: .top)], spacing: 14) {
                            ForEach(hits) { hit in
                                WallpaperCardView(wallpaper: hit.wallpaper, collection: hit.collection)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
    }

    private func collectionRow(_ c: WallpaperCollection) -> some View {
        HStack(spacing: 12) {
            RemoteImage(url: URL(string: c.coverURL), contentMode: .fill)
                .frame(width: 56, height: 74)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(c.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                let meta = [c.categoryNames.joined(separator: " · "), c.countText]
                    .filter { !$0.isEmpty }
                    .joined(separator: " · ")
                if !meta.isEmpty {
                    Text(meta)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if !c.updated.isEmpty {
                    Text(c.updated)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.secondary.opacity(0.6))
        }
        .padding(10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - 空查询时的推荐

    private var suggestionsView: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Text("热门关键词")
                    .font(.headline)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 86), spacing: 8, alignment: .leading)], alignment: .leading, spacing: 8) {
                    ForEach(keywords, id: \.self) { k in
                        Button {
                            query = k
                        } label: {
                            Text(k)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Theme.card, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("按分类查找")
                    .font(.headline)

                ForEach(store.catalog.categories) { cat in
                    NavigationLink(destination: CategoryDetailView(category: cat)) {
                        HStack(spacing: 10) {
                            Image(systemName: cat.icon)
                                .frame(width: 26)
                                .foregroundStyle(Theme.accent)
                            Text(cat.name)
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(store.collections(in: cat).count) 个合集")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(Color.secondary.opacity(0.6))
                        }
                        .font(.subheadline)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 28)
    }
}
