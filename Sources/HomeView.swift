import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: CatalogStore
    @State private var showRefreshError = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var featuredCategories: [WallCategory] {
        ["iphone", "ipad", "mac", "live", "ios", "macos"].compactMap { store.category(id: $0) }
            .filter { !store.collections(in: $0).isEmpty }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    heroCard
                    categoryChips
                    latestSection
                    featuredSections
                    FooterNoteView(text: "本 App 仅加载 AppleWalls 公开目录与 static.applewalls.com 压缩预览图，供个人侧载预览与收藏使用；仓库与应用均不包含任何壁纸原图，下载原图请前往 AppleWalls 官网。")
                        .padding(.horizontal, 16)
                }
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("AppleWalls")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task {
                            let ok = await store.refreshHome()
                            if !ok {
                                await MainActor.run { showRefreshError = true }
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("刷新首页")
                }
            }
            .refreshable {
                let ok = await store.refreshHome()
                if !ok {
                    await MainActor.run { showRefreshError = true }
                }
            }
            .alert("刷新失败", isPresented: $showRefreshError) {
                Button("好", role: .cancel) {}
            } message: {
                Text("网络不可用或 AppleWalls 页面结构发生变化，已继续使用离线目录。")
            }
        }
    }

    // MARK: - Hero

    private var heroCard: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Theme.heroGradient)

            Circle()
                .fill(Color.white.opacity(0.09))
                .frame(width: 210, height: 210)
                .offset(x: 250, y: -80)
            Circle()
                .fill(Color.white.opacity(0.07))
                .frame(width: 130, height: 130)
                .offset(x: 170, y: 90)
            Circle()
                .fill(Color.white.opacity(0.05))
                .frame(width: 80, height: 80)
                .offset(x: 305, y: 110)

            VStack(alignment: .leading, spacing: 7) {
                Text("Apple 壁纸 · 原生画廊")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text("按分类浏览 iPhone、iPad、Mac 与历代系统壁纸合集，加载公开压缩预览图。")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.86))
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    statPill("\(store.catalog.categories.count)", "分类")
                    statPill("\(store.catalog.collections.count)", "合集")
                    statPill("\(store.totalWallpaperCount)", "预览")
                }
                .padding(.top, 4)
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 196)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 8)
        .padding(.horizontal, 16)
    }

    private func statPill(_ value: String, _ label: String) -> some View {
        HStack(spacing: 3) {
            Text(value).font(.caption.weight(.bold))
            Text(label).font(.caption2)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.18), in: Capsule())
    }

    // MARK: - 分类入口

    private var categoryChips: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("按分类浏览", subtitle: "共 \(store.catalog.categories.count) 个分类 · 下拉可实时刷新最新合集")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(store.catalog.categories) { cat in
                        NavigationLink(destination: CategoryDetailView(category: cat)) {
                            VStack(spacing: 6) {
                                Image(systemName: cat.icon)
                                    .font(.system(size: 18, weight: .semibold))
                                    .frame(width: 52, height: 52)
                                    .foregroundStyle(Theme.accent)
                                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(Color.black.opacity(0.05), lineWidth: 0.5)
                                    )
                                Text(cat.name)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .frame(width: 66)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - 最新收录

    private var latestSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("最新收录", subtitle: "来自 AppleWalls /zh 的最新合集")

            LazyVGrid(columns: gridColumns, spacing: 18) {
                ForEach(Array(store.latestCollections.prefix(12))) { c in
                    NavigationLink(destination: CollectionDetailView(collection: c)) {
                        CollectionCardView(collection: c)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)

            if store.latestCollections.count > 12 {
                NavigationLink(destination: LatestAllView()) {
                    Text("查看全部 \(store.latestCollections.count) 个最新合集")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - 精选分类

    private var featuredSections: some View {
        VStack(alignment: .leading, spacing: 24) {
            ForEach(featuredCategories) { cat in
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label(cat.name, systemImage: cat.icon)
                            .font(.headline)
                        Spacer()
                        NavigationLink(destination: CategoryDetailView(category: cat)) {
                            Text("全部 \(store.collections(in: cat).count) 个")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(Theme.accent)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 12) {
                            ForEach(Array(store.collections(in: cat).prefix(8))) { c in
                                NavigationLink(destination: CollectionDetailView(collection: c)) {
                                    CollectionCardView(collection: c, width: 140)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
    }

    private func sectionTitle(_ title: String, subtitle: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.title3.weight(.bold))
            if let subtitle = subtitle {
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
    }
}

// MARK: - 全部最新合集

struct LatestAllView: View {
    @EnvironmentObject private var store: CatalogStore

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: gridColumns, spacing: 18) {
                ForEach(store.latestCollections) { c in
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
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("最新合集")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            _ = await store.refreshHome()
        }
    }
}
