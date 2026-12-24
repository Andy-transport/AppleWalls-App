import SwiftUI

struct FavoritesView: View {
    @EnvironmentObject private var store: CatalogStore

    private let columns = [
        GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .top)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                if store.favorites.isEmpty {
                    ContentUnavailableView(
                        "还没有收藏",
                        systemImage: "heart",
                        description: Text("在壁纸预览页点击右上角的心形，就能把喜欢的壁纸收在这里。")
                    )
                    .padding(.top, 80)
                } else {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(store.favorites) { fav in
                            favoriteCard(fav)
                        }
                    }
                    .padding(16)
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("收藏")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func collectionFor(_ fav: FavoriteRecord) -> WallpaperCollection? {
        if let c = store.collection(slug: fav.collectionSlug) {
            return c
        }
        if !fav.collectionURL.isEmpty {
            let path = fav.collectionPath.isEmpty ? "/zh" : fav.collectionPath
            return WallpaperCollection.placeholder(path: path, title: fav.collectionTitle)
        }
        return nil
    }

    private func favoriteCard(_ fav: FavoriteRecord) -> some View {
        let col = collectionFor(fav)
        return ZStack(alignment: .topTrailing) {
            NavigationLink(destination: WallpaperDetailView(wallpaper: fav.wallpaper, collection: col)) {
                VStack(alignment: .leading, spacing: 6) {
                    Color.clear
                        .aspectRatio(9.0 / 16.0, contentMode: .fit)
                        .overlay(
                            RemoteImage(url: fav.gridURL, contentMode: .fill)
                        )
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(alignment: .bottom) {
                            if !fav.resolution.isEmpty || !fav.size.isEmpty {
                                HStack(spacing: 4) {
                                    if !fav.resolution.isEmpty { Text(fav.resolution) }
                                    if !fav.resolution.isEmpty && !fav.size.isEmpty { Text("·") }
                                    if !fav.size.isEmpty { Text(fav.size) }
                                }
                                .font(.system(size: 9.5, weight: .semibold).monospacedDigit())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(Color.black.opacity(0.5), in: Capsule())
                                .padding(6)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            }
                        }

                    Text(fav.title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    if !fav.collectionTitle.isEmpty {
                        Text(fav.collectionTitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .buttonStyle(.plain)

            Button {
                store.removeFavorite(id: fav.id)
            } label: {
                Image(systemName: "heart.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(7)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .padding(6)
            .accessibilityLabel("取消收藏")
        }
        .contextMenu {
            Button(role: .destructive) {
                store.removeFavorite(id: fav.id)
            } label: {
                Label("取消收藏", systemImage: "heart.slash")
            }
        }
    }
}
