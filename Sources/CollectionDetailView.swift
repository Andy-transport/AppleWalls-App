import SwiftUI

struct CollectionDetailView: View {
    @EnvironmentObject private var store: CatalogStore
    @State private var collection: WallpaperCollection
    @State private var showRefreshError = false
    @State private var isRefreshing = false

    private let columns = [
        GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .top)
    ]

    init(collection: WallpaperCollection) {
        _collection = State(initialValue: collection)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                if collection.wallpapers.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(collection.wallpapers) { wallpaper in
                            WallpaperCardView(wallpaper: wallpaper, collection: collection)
                        }
                    }
                    .padding(.horizontal, 16)
                }

                FooterNoteView(text: "预览图来自 AppleWalls 公开 CDN 的压缩版本；点击壁纸可全屏缩放、保存预览图、分享，或跳转 AppleWalls 详情页下载原图。")
                    .padding(.horizontal, 16)
            }
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(collection.title)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await refresh()
        }
        .alert("刷新失败", isPresented: $showRefreshError) {
            Button("好", role: .cancel) {}
        } message: {
            Text("无法从 AppleWalls 获取该合集的最新列表，已保留当前内容。")
        }
    }

    // MARK: - 头部信息

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    InfoPill(text: collection.kind.isEmpty ? "合集" : collection.kind, icon: "square.on.square", tint: Theme.accent)
                    if !collection.updated.isEmpty {
                        InfoPill(text: collection.updated, icon: "calendar")
                    }
                    if !collection.countText.isEmpty {
                        InfoPill(text: collection.countText, icon: "photo.stack")
                    }
                    ForEach(collection.badges, id: \.self) { badge in
                        InfoPill(text: badge, icon: "sparkles", tint: Theme.accentPurple)
                    }
                }
            }

            Text(collection.title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if !collection.subtitleLine.isEmpty {
                Text(collection.subtitleLine)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if !collection.formats.isEmpty {
                        InfoPill(text: collection.formats.joined(separator: " / "), icon: "doc.text")
                    }
                    ForEach(collection.resolutions.prefix(4), id: \.self) { res in
                        InfoPill(text: res, icon: "aspectratio")
                    }
                    if !collection.categoryNames.isEmpty {
                        InfoPill(text: collection.categoryNames.joined(separator: " · "), icon: "tag")
                    }
                }
            }

            if let url = URL(string: collection.url) {
                Link(destination: url) {
                    HStack(spacing: 5) {
                        Image(systemName: "safari")
                        Text("在 AppleWalls 官网查看此合集")
                        Spacer()
                        Image(systemName: "arrow.up.right")
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }

            if isRefreshing {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("正在从网页解析最新壁纸列表…").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            ContentUnavailableView(
                "暂未缓存壁纸列表",
                systemImage: "photo.on.rectangle.angled",
                description: Text("这个合集来自实时刷新，点击下方按钮从合集页解析最新壁纸。")
            )
            Button {
                Task {
                    await MainActor.run { isRefreshing = true }
                    await refresh()
                    await MainActor.run { isRefreshing = false }
                }
            } label: {
                Label("从网页加载", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Theme.accent, in: Capsule())
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 30)
    }

    // MARK: - 刷新

    private func refresh() async {
        await MainActor.run { isRefreshing = true }
        let updated = await store.refreshCollection(slug: collection.slug)
        await MainActor.run {
            isRefreshing = false
            if let updated = updated {
                collection = updated
            } else {
                showRefreshError = true
            }
        }
    }
}
