import Foundation

// MARK: - AppleWalls 公开页面 HTML 解析（仅用于目录与预览图元数据）

struct ParsedCollection {
    var title: String
    var summary: String
    var updated: String
    var countText: String
    var formats: [String]
    var resolutions: [String]
    var badges: [String]
    var wallpapers: [Wallpaper]
}

enum HTMLParser {

    // MARK: - 基础工具

    private static func regex(_ pattern: String, options: NSRegularExpression.Options = [.caseInsensitive, .dotMatchesLineSeparators]) -> NSRegularExpression {
        // 模式均为内部常量，失败时返回一个不匹配任何内容的表达式
        return (try? NSRegularExpression(pattern: pattern, options: options))
            ?? (try! NSRegularExpression(pattern: "(?!)", options: []))
    }

    private static func allMatches(_ pattern: String, in text: String) -> [NSTextCheckingResult] {
        let ns = text as NSString
        return regex(pattern).matches(in: text, options: [], range: NSRange(location: 0, length: ns.length))
    }

    private static func firstMatch(_ pattern: String, in text: String) -> NSTextCheckingResult? {
        let ns = text as NSString
        return regex(pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]).firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length))
    }

    private static func group(_ text: String, _ match: NSTextCheckingResult?, _ index: Int = 1) -> String {
        guard let match = match, index < match.numberOfRanges else { return "" }
        let r = match.range(at: index)
        guard r.location != NSNotFound else { return "" }
        return (text as NSString).substring(with: r)
    }

    static func decodeEntities(_ s: String) -> String {
        var out = s
        let map = [
            "&amp;": "&", "&quot;": "\"", "&#x27;": "'", "&#39;": "'",
            "&lt;": "<", "&gt;": ">", "&nbsp;": " ", "&#x2F;": "/"
        ]
        for (k, v) in map { out = out.replacingOccurrences(of: k, with: v) }
        return out
    }

    static func stripTags(_ s: String) -> String {
        var out = s.replacingOccurrences(of: "<!--.*?-->", with: " ", options: .regularExpression)
        out = out.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        out = decodeEntities(out)
        out = out.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func attr(_ name: String, in head: String) -> String {
        let m = firstMatch(name + "=\"([^\"]*)\"", in: head)
        return decodeEntities(group(head, m))
    }

    static func pickSrcset(_ srcset: String, want: Int) -> String {
        guard !srcset.isEmpty else { return "" }
        var best = ""
        var bestDiff = Int.max
        for part in srcset.split(separator: ",") {
            let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines)
            let bits = trimmed.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            guard bits.count == 2 else { continue }
            let url = String(bits[0])
            let widthStr = String(bits[1]).replacingOccurrences(of: "w", with: "")
            guard let width = Int(widthStr) else { continue }
            let diff = abs(width - want)
            if diff < bestDiff {
                bestDiff = diff
                best = url
            }
        }
        return decodeEntities(best)
    }

    private static func isImageURL(_ s: String) -> Bool {
        let lower = s.lowercased()
        if lower.contains("?") {
            let base = lower.components(separatedBy: "?").first ?? lower
            return base.hasSuffix(".webp") || base.hasSuffix(".jpg") || base.hasSuffix(".jpeg") || base.hasSuffix(".png")
        }
        return lower.hasSuffix(".webp") || lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg") || lower.hasSuffix(".png")
    }

    // MARK: - 首页

    static func parseHome(_ html: String) -> ParsedHome {
        var latest: [(path: String, title: String)] = []
        var cards: [String: HomeCard] = [:]

        // 首页内嵌的合集 ItemList（最新排序）
        if let m = firstMatch("<script[^>]*id=\"homepage-wallpaper-collection-data\"[^>]*>([\\s\\S]*?)</script>", in: html) {
            let jsonText = group(html, m)
            if let data = jsonText.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let main = obj["mainEntity"] as? [String: Any],
               let items = main["itemListElement"] as? [[String: Any]] {
                let sorted = items.sorted { a, b in
                    let pa = (a["position"] as? Int) ?? 0
                    let pb = (b["position"] as? Int) ?? 0
                    return pa < pb
                }
                for item in sorted {
                    guard let url = item["url"] as? String, url.contains("/zh/wallpapers/") else { continue }
                    let path = url.replacingOccurrences(of: "https://applewalls.com", with: "")
                    let name = (item["name"] as? String) ?? ""
                    latest.append((path: path, title: name))
                }
            }
        }

        // 首页卡片
        for a in allMatches("<article[^>]*>[\\s\\S]*?</article>", in: html) {
            let article = group(html, a, 0)
            guard let anchor = firstMatch("<a[^>]*href=\"(/zh/wallpapers/[^\"]+)\"", in: article) else { continue }
            let path = decodeEntities(group(article, anchor, 1))
            if path.isEmpty { continue }
            let h3 = firstMatch("<h3[^>]*>([\\s\\S]*?)</h3>", in: article)
            let title = stripTags(group(article, h3))
            let img = firstMatch("<img[^>]*?src=\"([^\"]+)\"", in: article)
            let cover = decodeEntities(group(article, img))
            let time = firstMatch("<time[^>]*>([\\s\\S]*?)</time>", in: article)
            let updated = stripTags(group(article, time))
            let text = stripTags(article)
            let countMatch = firstMatch("(\\d+\\s*(?:张|段)[^\\s]*)\\s*$", in: text)
            var countText = stripTags(group(text, countMatch))
            if countText.isEmpty, let cm = firstMatch("(\\d+)\\s*(张|段)", in: text) {
                countText = stripTags(group(text, cm, 0))
            }
            cards[path] = HomeCard(path: path, title: title, cover: cover, updated: updated, countText: countText)
        }

        return ParsedHome(latest: latest, cards: cards)
    }

    // MARK: - 分类页

    static func parseCategory(_ html: String) -> [CategoryCard] {
        var cards: [CategoryCard] = []
        for m in allMatches("<article[^>]*data-source-area=\"category_grid\"[\\s\\S]*?</article>", in: html) {
            let a = group(html, m, 0)
            guard let hm = firstMatch("<a[^>]*href=\"(/zh/wallpapers/[^\"]+)\"", in: a) else { continue }
            let realPath = decodeEntities(group(a, hm, 1))
            let h2 = firstMatch("<h2[^>]*>[\\s\\S]*?<a[^>]*>([\\s\\S]*?)</a>", in: a)
            let title = stripTags(group(a, h2))
            let img = firstMatch("<img[^>]*?src=\"([^\"]+)\"", in: a)
            let cover = decodeEntities(group(a, img))
            let badge = firstMatch("class=\"pointer-events-none[^\"]*\"[^>]*>([^<]+)</span>", in: a)
            let kind = stripTags(group(a, badge)).isEmpty ? "合集" : stripTags(group(a, badge))
            let text = stripTags(a)
            let updated = group(text, firstMatch("(20\\d{2}-\\d{2}-\\d{2})", in: text))
            cards.append(CategoryCard(path: realPath, title: title, kind: kind, updated: updated, cover: cover))
        }
        return cards
    }

    // MARK: - 合集详情页

    static func parseCollection(_ html: String) -> ParsedCollection {
        // 1) JSON-LD ImageGallery
        var gallery: [String: Any] = [:]
        for m in allMatches("<script[^>]*type=\"application/ld\\+json\"[^>]*>([\\s\\S]*?)</script>", in: html) {
            let jsonText = group(html, m)
            guard let data = jsonText.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
            if (obj["@type"] as? String) == "ImageGallery" {
                gallery = obj
            }
        }

        var mediaByURL: [String: [String: Any]] = [:]
        if let media = gallery["associatedMedia"] as? [[String: Any]] {
            for item in media {
                if let url = item["url"] as? String, !url.isEmpty {
                    mediaByURL[url] = item
                }
            }
        }

        // 2) 壁纸卡片
        var wallpapers: [Wallpaper] = []
        let articlePattern = "<article[^>]*data-source-area=\"(?:wallpaper_grid|upcoming_concept)\"[\\s\\S]*?</article>"
        for m in allMatches(articlePattern, in: html) {
            let a = group(html, m, 0)
            guard let headMatch = firstMatch("<article[^>]*>", in: a) else { continue }
            let head = group(a, headMatch, 0)
            let wpID = attr("data-wallpaper-id", in: head)
            let mediaType = attr("data-media-type", in: head).isEmpty ? "image" : attr("data-media-type", in: head)

            let imgTagMatch = firstMatch("<img[^>]*>", in: a)
            let imgTag = group(a, imgTagMatch, 0)
            let src = decodeEntities(attr("src", in: imgTag))
            let srcset = decodeEntities(attr("srcSet", in: imgTag))
            let alt = attr("alt", in: imgTag)

            let badgeMatch = firstMatch("class=\"absolute bottom-3 right-3[^\"]*\"[^>]*>([^<]+)</span>", in: a)
            let fmt = stripTags(group(a, badgeMatch))

            let h3 = firstMatch("<h3[^>]*>([\\s\\S]*?)</h3>", in: a)
            var title = stripTags(group(a, h3))
            if title.isEmpty { title = alt }

            var detailPath = ""
            if let dm = firstMatch("href=\"(/zh/wallpapers/[^\"]+)\"[^>]*>图片详情", in: a) {
                detailPath = decodeEntities(group(a, dm))
            }
            let detailURL = detailPath.isEmpty ? "" : "https://applewalls.com" + detailPath

            let text = stripTags(a)
            var width = 0
            var height = 0
            if let rm = firstMatch("(\\d+)\\s*×\\s*(\\d+)\\s*px", in: text) {
                width = Int(group(text, rm, 1)) ?? 0
                height = Int(group(text, rm, 2)) ?? 0
            } else if let rm = firstMatch("\\((\\d+)\\s*×\\s*(\\d+)\\)", in: alt) {
                width = Int(group(alt, rm, 1)) ?? 0
                height = Int(group(alt, rm, 2)) ?? 0
            }

            var size = ""
            if let sm = firstMatch("(\\d+(?:\\.\\d+)?\\s*(?:MB|KB|GB|B))", in: text) {
                size = stripTags(group(text, sm, 1))
            }

            var largePreview = ""
            if !detailURL.isEmpty, let item = mediaByURL[detailURL], let cu = item["contentUrl"] as? String, isImageURL(cu) {
                largePreview = cu
            }
            if largePreview.isEmpty {
                largePreview = pickSrcset(srcset, want: 700)
                if largePreview.isEmpty { largePreview = src }
            }

            let preview700 = pickSrcset(srcset, want: 700).isEmpty ? src : pickSrcset(srcset, want: 700)
            let preview320 = pickSrcset(srcset, want: 320).isEmpty ? preview700 : pickSrcset(srcset, want: 320)

            if wpID.isEmpty { continue }
            wallpapers.append(Wallpaper(
                id: wpID,
                title: title,
                resolution: (width > 0 && height > 0) ? "\(width) × \(height)" : "",
                width: width,
                height: height,
                format: fmt,
                size: size,
                mediaType: mediaType,
                detailPath: detailPath,
                detailURL: detailURL,
                previewURL: preview700,
                previewSmallURL: preview320,
                largePreviewURL: largePreview,
                detailOgImage: (mediaByURL[detailURL]?["contentUrl"] as? String) ?? ""
            ))
        }

        let title = (gallery["name"] as? String) ?? ""
        let summary = (gallery["description"] as? String) ?? ""
        let plain = stripTags(html)

        var countText = ""
        if let cm = firstMatch("(\\d+)\\s*(?:张壁纸|段动态壁纸)", in: plain) {
            countText = stripTags(group(plain, cm, 0))
        }
        if countText.isEmpty { countText = "\(wallpapers.count) 张壁纸" }

        let updated = group(plain, firstMatch("(20\\d{2}/\\d{2}/\\d{2})", in: plain))

        var formats: [String] = []
        for w in wallpapers where !w.format.isEmpty && !formats.contains(w.format) {
            formats.append(w.format)
        }
        formats.sort()

        var resolutions: [String] = []
        for w in wallpapers where !w.resolution.isEmpty && !resolutions.contains(w.resolution) {
            resolutions.append(w.resolution)
        }
        resolutions.sort()

        var badges: [String] = []
        if plain.contains("HD 原图") { badges.append("HD 原图") }
        if plain.contains("4K") { badges.append("4K") }

        return ParsedCollection(
            title: title,
            summary: summary,
            updated: updated,
            countText: countText,
            formats: formats,
            resolutions: resolutions,
            badges: badges,
            wallpapers: wallpapers
        )
    }
}
