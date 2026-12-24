import SwiftUI
import UIKit

// MARK: - 远程图片（AsyncImage + 占位/加载态）

struct RemoteImage: View {
    let url: URL?
    var contentMode: ContentMode = .fill
    var showsProgress: Bool = true

    var body: some View {
        AsyncImage(url: url, transaction: Transaction(animation: .easeInOut(duration: 0.25))) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            case .failure:
                placeholder(showProgress: false)
            case .empty:
                placeholder(showProgress: showsProgress)
            @unknown default:
                placeholder(showProgress: false)
            }
        }
    }

    private func placeholder(showProgress: Bool) -> some View {
        ZStack {
            Theme.placeholder
            if showProgress {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "photo")
                    .font(.title3)
                    .foregroundStyle(Color.secondary.opacity(0.45))
            }
        }
    }
}

// MARK: - 徽标 / 标签

struct KindBadge: View {
    let text: String
    var body: some View {
        Text(text.isEmpty ? "合集" : text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color.black.opacity(0.45), in: Capsule())
    }
}

struct InfoPill: View {
    let text: String
    var icon: String? = nil
    var tint: Color = .secondary

    var body: some View {
        HStack(spacing: 4) {
            if let icon = icon {
                Image(systemName: icon).font(.caption2.weight(.semibold))
            }
            Text(text).font(.caption.weight(.medium))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Theme.surface, in: Capsule())
    }
}

// MARK: - 合集卡片

struct CollectionCardView: View {
    let collection: WallpaperCollection
    var width: CGFloat? = nil
    var showsTitle: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .topTrailing) {
                Color.clear
                    .aspectRatio(3.0 / 4.0, contentMode: .fit)
                    .overlay(
                        RemoteImage(url: URL(string: collection.coverURL), contentMode: .fill)
                    )
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.black.opacity(0.06), lineWidth: 0.5)
                    )

                KindBadge(text: collection.kind)
                    .padding(7)
            }
            .frame(width: width)
            .shadow(color: Theme.cardShadow, radius: 8, x: 0, y: 4)

            if showsTitle {
                Text(collection.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 4) {
                    if !collection.countText.isEmpty {
                        Text(collection.countText)
                    }
                    if !collection.updated.isEmpty {
                        Text("·")
                        Text(collection.updated)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
        .frame(width: width, alignment: .leading)
    }
}

// MARK: - 壁纸网格卡片

struct WallpaperCardView: View {
    let wallpaper: Wallpaper
    let collection: WallpaperCollection

    var body: some View {
        NavigationLink(destination: WallpaperDetailView(wallpaper: wallpaper, collection: collection)) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    Color.clear
                        .aspectRatio(9.0 / 16.0, contentMode: .fit)
                        .overlay(
                            RemoteImage(url: wallpaper.gridURL, contentMode: .fill)
                        )
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .overlay(alignment: .topTrailing) {
                    if !wallpaper.format.isEmpty {
                        Text(wallpaper.format)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.45), in: Capsule())
                            .padding(6)
                    }
                }
                .overlay(alignment: .topLeading) {
                    if wallpaper.isLive {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(.white.opacity(0.9))
                            .shadow(radius: 3)
                            .padding(6)
                    }
                }
                .overlay(alignment: .bottom) {
                    if !wallpaper.resolution.isEmpty || !wallpaper.size.isEmpty {
                        HStack(spacing: 4) {
                            if !wallpaper.resolution.isEmpty {
                                Text(wallpaper.resolution)
                            }
                            if !wallpaper.resolution.isEmpty && !wallpaper.size.isEmpty {
                                Text("·")
                            }
                            if !wallpaper.size.isEmpty {
                                Text(wallpaper.size)
                            }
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
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.06), lineWidth: 0.5)
                )

                Text(wallpaper.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 详情页操作按钮

struct DetailActionButton: View {
    let systemName: String
    let title: String
    var isLoading: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Group {
                    if isLoading {
                        ProgressView()
                            .tint(.white)
                            .frame(height: 22)
                    } else {
                        Image(systemName: systemName)
                            .font(.system(size: 19, weight: .semibold))
                            .frame(height: 22)
                    }
                }
                Text(title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .foregroundStyle(.white)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 分享面板

struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - 提示条

struct FooterNoteView: View {
    let text: String
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(text)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
    }
}
