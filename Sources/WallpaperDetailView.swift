import SwiftUI
import Photos
import UIKit

struct WallpaperDetailView: View {
    @EnvironmentObject private var store: CatalogStore
    @Environment(\.openURL) private var openURL

    let wallpaper: Wallpaper
    let collection: WallpaperCollection?

    @State private var currentScale: CGFloat = 1
    @State private var baseScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    @State private var isSaving = false
    @State private var isPreparingShare = false
    @State private var isSharing = false
    @State private var shareItems: [Any] = []

    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    init(wallpaper: Wallpaper, collection: WallpaperCollection?) {
        self.wallpaper = wallpaper
        self.collection = collection
    }

    private var downloadURL: URL? {
        if let u = wallpaper.downloadPageURL { return u }
        if let col = collection, let u = URL(string: col.url) { return u }
        return URL(string: "https://applewalls.com/zh")
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                zoomArea
                panel
            }
        }
        .navigationTitle(wallpaper.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(Color.black, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    store.toggleFavorite(wallpaper: wallpaper, collection: collection)
                } label: {
                    Image(systemName: store.isFavorite(wallpaper.id) ? "heart.fill" : "heart")
                        .foregroundStyle(store.isFavorite(wallpaper.id) ? Theme.accent : Color.white)
                }
                .accessibilityLabel(store.isFavorite(wallpaper.id) ? "取消收藏" : "收藏")
            }
        }
        .sheet(isPresented: $isSharing) {
            ShareSheet(activityItems: shareItems)
        }
        .alert(alertTitle, isPresented: $showAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }

    // MARK: - 可缩放预览

    private var zoomArea: some View {
        GeometryReader { geo in
            ZStack {
                Color.black

                RemoteImage(url: wallpaper.bestPreviewURL, contentMode: .fit)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .scaleEffect(currentScale * baseScale)
                    .offset(offset)
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in
                                baseScale = value
                            }
                            .onEnded { value in
                                let next = currentScale * value
                                currentScale = min(max(next, 1), 5)
                                baseScale = 1
                                if currentScale <= 1 {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        offset = .zero
                                        lastOffset = .zero
                                    }
                                } else {
                                    clampOffset(in: geo.size)
                                }
                            }
                    )
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 4)
                            .onChanged { value in
                                guard currentScale > 1 else { return }
                                offset = CGSize(
                                    width: lastOffset.width + value.translation.width,
                                    height: lastOffset.height + value.translation.height
                                )
                            }
                            .onEnded { _ in
                                if currentScale > 1 {
                                    clampOffset(in: geo.size)
                                }
                                lastOffset = offset
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            if currentScale > 1 {
                                currentScale = 1
                                offset = .zero
                                lastOffset = .zero
                            } else {
                                currentScale = 2
                            }
                        }
                    }
            }
            .clipped()
            .overlay(alignment: .bottomTrailing) {
                if currentScale > 1 {
                    Text(String(format: "%.1fx", currentScale))
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.5), in: Capsule())
                        .padding(10)
                }
            }
            .overlay(alignment: .topLeading) {
                if wallpaper.isLive {
                    Label("动态壁纸预览", systemImage: "play.circle.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.5), in: Capsule())
                        .padding(10)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func clampOffset(in size: CGSize) {
        let maxX = max(0, size.width * (currentScale - 1) / 2)
        let maxY = max(0, size.height * (currentScale - 1) / 2)
        let x = min(max(offset.width, -maxX), maxX)
        let y = min(max(offset.height, -maxY), maxY)
        offset = CGSize(width: x, height: y)
        lastOffset = offset
    }

    // MARK: - 底部信息与操作

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(wallpaper.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    if let col = collection, !col.title.isEmpty {
                        Text(col.title)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.6))
                            .lineLimit(1)
                    }
                }
                Spacer()
                if !wallpaper.format.isEmpty {
                    Text(wallpaper.format)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.16), in: Capsule())
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if !wallpaper.resolution.isEmpty {
                        panelChip(icon: "aspectratio", text: wallpaper.resolution)
                    }
                    if !wallpaper.size.isEmpty {
                        panelChip(icon: "internaldrive", text: wallpaper.size)
                    }
                    panelChip(icon: wallpaper.isLive ? "video.fill" : "photo.fill",
                              text: wallpaper.isLive ? "动态壁纸" : "静态壁纸")
                    panelChip(icon: "hand.pinch", text: "双指缩放 · 双击放大")
                }
            }

            HStack(spacing: 8) {
                DetailActionButton(systemName: "square.and.arrow.down", title: "保存预览图", isLoading: isSaving) {
                    savePreviewImage()
                }
                DetailActionButton(systemName: "square.and.arrow.up", title: "分享", isLoading: isPreparingShare) {
                    shareWallpaper()
                }
                DetailActionButton(systemName: "safari", title: "原图下载页") {
                    if let url = downloadURL {
                        openURL(url)
                    }
                }
            }

            Text("「保存预览图」仅保存 AppleWalls 公开的压缩预览图；原图下载将在 AppleWalls 官网详情页完成。")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.5))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .background(Color(white: 0.07))
    }

    private func panelChip(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.caption2.weight(.semibold))
            Text(text).font(.caption)
        }
        .foregroundStyle(.white.opacity(0.9))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.12), in: Capsule())
    }

    // MARK: - 保存 / 分享

    private func loadPreviewImage() async -> UIImage? {
        guard let url = wallpaper.bestPreviewURL else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        guard let (data, _) = try? await URLSession.shared.data(for: request) else { return nil }
        return UIImage(data: data)
    }

    private func savePreviewImage() {
        guard !isSaving else { return }
        isSaving = true
        Task {
            let image = await loadPreviewImage()
            guard let image = image else {
                await MainActor.run {
                    isSaving = false
                    alertTitle = "保存失败"
                    alertMessage = "无法下载预览图，请检查网络后重试。"
                    showAlert = true
                }
                return
            }

            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard status == .authorized || status == .limited else {
                await MainActor.run {
                    isSaving = false
                    alertTitle = "无法访问相册"
                    alertMessage = "请在系统设置中允许 AppleWalls 添加照片到相册。"
                    showAlert = true
                }
                return
            }

            do {
                try await PHPhotoLibrary.shared().performChanges {
                    _ = PHAssetChangeRequest.creationRequestForAsset(from: image)
                }
                await MainActor.run {
                    isSaving = false
                    alertTitle = "已保存"
                    alertMessage = "预览图已保存到相册。"
                    showAlert = true
                }
            } catch {
                await MainActor.run {
                    isSaving = false
                    alertTitle = "保存失败"
                    alertMessage = error.localizedDescription
                    showAlert = true
                }
            }
        }
    }

    private func shareWallpaper() {
        guard !isPreparingShare else { return }
        isPreparingShare = true
        Task {
            let image = await loadPreviewImage()
            await MainActor.run {
                isPreparingShare = false
                var items: [Any] = []
                if let image = image { items.append(image) }
                if let url = downloadURL { items.append(url) }
                guard !items.isEmpty else {
                    alertTitle = "分享失败"
                    alertMessage = "无法准备分享内容，请检查网络后重试。"
                    showAlert = true
                    return
                }
                shareItems = items
                isSharing = true
            }
        }
    }
}
