#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
AppleWalls 公开目录抓取脚本（仅抓取公开 HTML 目录与 static.applewalls.com 压缩预览图地址）。
不调用 robots.txt 禁止的 /api/v1/download 接口，也不下载任何壁纸原图。
输出 Resources/catalog.json 供 App 离线兜底使用。
"""
import datetime
import html
import json
import os
import re
import sys
import time
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR = os.path.join(ROOT, "raw")
OUT = os.path.join(ROOT, "Resources", "catalog.json")
BASE = "https://applewalls.com"
UA = ("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 "
      "(KHTML, like Gecko) Version/17.0 Safari/605.1.15")

CATEGORIES = [
    # id, name, icon (SF Symbol), path
    ("iphone", "iPhone", "iphone", "/zh/iphone-wallpapers"),
    ("ipad", "iPad", "ipad", "/zh/ipad-wallpapers"),
    ("mac", "Mac", "laptopcomputer", "/zh/mac-wallpapers"),
    ("live", "动态壁纸", "livephoto", "/zh/live-wallpapers"),
    ("ios", "iOS", "square.stack.3d.up", "/zh/ios-wallpapers"),
    ("ipados", "iPadOS", "rectangle.stack", "/zh/ipados-wallpapers"),
    ("macos", "macOS", "desktopcomputer", "/zh/macos-wallpapers"),
    ("apple-home", "Apple Home", "house.fill", "/zh/apple-home-wallpapers"),
    ("apple-carplay", "Apple CarPlay", "car.fill", "/zh/apple-carplay-wallpapers"),
    ("apple-stores", "Apple Store", "bag.fill", "/zh/apple-stores-wallpapers"),
    ("apple-pride", "Apple Pride", "rainbow", "/zh/apple-pride-wallpapers"),
    ("special-editions", "特别版", "star.fill", "/zh/special-editions-wallpapers"),
    ("wwdc", "WWDC", "macwindow", "/zh/wwdc-wallpapers"),
    ("new-year", "新年壁纸", "gift.fill", "/zh/new-year-wallpapers"),
    ("apple-events-invites", "发布会邀请函", "envelope.fill", "/zh/apple-events-invites-wallpapers"),
    ("wwdc-invites", "WWDC 邀请函", "envelope.open.fill", "/zh/wwdc-invites-wallpapers"),
]

CATEGORY_ALIASES = {
    "special-editions": "special-editions",
    "apple-stores": "apple-stores",
    "apple-events-invites": "apple-events-invites",
    "wwdc-invites": "wwdc-invites",
    "new-year": "new-year",
    "apple-home": "apple-home",
    "apple-carplay": "apple-carplay",
    "apple-pride": "apple-pride",
}


def fetch(path, cache_name, delay=0.35):
    os.makedirs(RAW_DIR, exist_ok=True)
    cache_path = os.path.join(RAW_DIR, cache_name)
    if os.path.exists(cache_path) and os.path.getsize(cache_path) > 2000:
        with open(cache_path, encoding="utf-8", errors="replace") as f:
            return f.read()
    url = BASE + path if path.startswith("/") else path
    last_err = None
    for attempt in range(3):
        try:
            req = urllib.request.Request(url, headers={
                "User-Agent": UA,
                "Accept-Language": "zh-CN,zh;q=0.9",
                "Accept": "text/html,application/xhtml+xml",
            })
            with urllib.request.urlopen(req, timeout=30) as resp:
                data = resp.read()
            text = data.decode("utf-8", errors="replace")
            with open(cache_path, "w", encoding="utf-8") as f:
                f.write(text)
            time.sleep(delay)
            return text
        except Exception as exc:  # noqa: BLE001
            last_err = exc
            time.sleep(1.5 * (attempt + 1))
    print("  ! fetch failed", url, last_err, file=sys.stderr)
    return ""


def strip_tags(s):
    s = re.sub(r"<!--.*?-->", "", s, flags=re.S)
    s = re.sub(r"<[^>]+>", "", s)
    return re.sub(r"\s+", " ", html.unescape(s)).strip()


def parse_home_latest(home_html):
    m = re.search(
        r'<script id="homepage-wallpaper-collection-data"[^>]*>(.*?)</script>',
        home_html, flags=re.S)
    if not m:
        return []
    try:
        data = json.loads(m.group(1))
    except Exception:  # noqa: BLE001
        return []
    items = data.get("mainEntity", {}).get("itemListElement", [])
    out = []
    for it in sorted(items, key=lambda x: x.get("position", 0)):
        url = it.get("url", "")
        if "/zh/wallpapers/" in url:
            out.append({"url": url, "name": it.get("name", "")})
    return out


def parse_category(h, cat_id):
    """解析分类页里的合集卡片（data-source-area="category_grid"）。"""
    arts = re.findall(
        r'<article[^>]*data-source-area="category_grid".*?</article>', h, flags=re.S)
    items = []
    for a in arts:
        head = re.match(r"<article[^>]*>", a).group(0)
        href = re.search(r'href="(/zh/wallpapers/[^"]+)"', a)
        if not href:
            continue
        path = href.group(1)
        title = ""
        m = re.search(r"<h2[^>]*>.*?<a[^>]*>(.*?)</a>", a, flags=re.S)
        if m:
            title = strip_tags(m.group(1))
        cover = re.search(r'<img[^>]*src="([^"]+)"', a)
        cover_srcset = re.search(r'srcSet="([^"]+)"', a)
        badge = re.search(
            r'class="pointer-events-none[^"]*"[^>]*>([^<]+)</span>', a)
        updated = re.search(r"(\d{4}-\d{2}-\d{2})", strip_tags(a))
        items.append({
            "path": path,
            "title": title,
            "kind": badge.group(1).strip() if badge else "合集",
            "updated": updated.group(1) if updated else "",
            "cover": cover.group(1) if cover else "",
            "coverSrcset": html.unescape(cover_srcset.group(1)) if cover_srcset else "",
        })
    return items


def pick_srcset(srcset, want=700):
    """从 srcset 里挑出最接近目标宽度的 URL。"""
    best = None
    best_diff = 1e9
    for part in srcset.split(","):
        part = part.strip()
        if not part:
            continue
        bits = part.rsplit(" ", 1)
        if len(bits) != 2:
            continue
        url, w = bits
        m = re.match(r"(\d+)w", w.strip())
        if not m:
            continue
        width = int(m.group(1))
        diff = abs(width - want)
        if diff < best_diff:
            best_diff = diff
            best = url
    return best


def parse_collection(h, path):
    """解析一个合集页：标题、简介、壁纸条目（包含分辨率/格式/大小/详情页/预览图）。"""
    # JSON-LD
    ld_gallery = None
    ld_breadcrumb = None
    for block in re.findall(
            r'<script[^>]*type="application/ld\+json"[^>]*>(.*?)</script>', h, flags=re.S):
        try:
            d = json.loads(block)
        except Exception:  # noqa: BLE001
            continue
        if isinstance(d, dict) and d.get("@type") == "ImageGallery":
            ld_gallery = d
        if isinstance(d, dict) and d.get("@type") == "BreadcrumbList":
            ld_breadcrumb = d

    title = (ld_gallery or {}).get("name", "")
    if not title:
        m = re.search(r"<h1[^>]*>(.*?)</h1>", h, flags=re.S)
        title = strip_tags(m.group(1)) if m else path
    description = (ld_gallery or {}).get("description", "")

    media_by_url = {}
    for m in (ld_gallery or {}).get("associatedMedia", []) or []:
        u = (m.get("url") or "").strip()
        if u:
            media_by_url[u] = m

    # 分析卡片（普通合集用 wallpaper_grid，概念页用 upcoming_concept）
    arts = re.findall(
        r'<article[^>]*data-source-area="(?:wallpaper_grid|upcoming_concept)".*?</article>',
        h, flags=re.S)
    wallpapers = []
    for a in arts:
        head = re.match(r"<article[^>]*>", a).group(0)

        def attr(name):
            m = re.search(name + r'="([^"]*)"', head)
            return m.group(1) if m else ""

        wp_id = attr("data-wallpaper-id")
        media_type = attr("data-media-type") or "image"

        img = re.search(r'<img[^>]*src="([^"]+)"', a)
        src = html.unescape(img.group(1)) if img else ""
        srcset_m = re.search(r'srcSet="([^"]+)"', a)
        srcset = html.unescape(srcset_m.group(1)) if srcset_m else ""
        img_alt = ""
        alt_m = re.search(r'<img[^>]*alt="([^"]*)"', a)
        if alt_m:
            img_alt = html.unescape(alt_m.group(1))

        badge_m = re.search(
            r'class="absolute bottom-3 right-3[^"]*"[^>]*>([^<]+)</span>', a)
        fmt = badge_m.group(1).strip() if badge_m else ""

        h3 = re.search(r'<h3[^>]*>(.*?)</h3>', a, flags=re.S)
        wp_title = strip_tags(h3.group(1)) if h3 else (img_alt or "")

        detail_m = re.search(r'href="(/zh/wallpapers/[^"]+)"[^>]*>图片详情', a)
        detail_path = detail_m.group(1) if detail_m else ""
        if not detail_path:
            # 概念页无图片详情页：返回合集页
            detail_path = ""

        text = strip_tags(a)
        res_m = re.search(r"(\d+)\s*×\s*(\d+)\s*px", text)
        if not res_m:
            res_m = re.search(r"\((\d+)\s*×\s*(\d+)\)", img_alt)
        width = int(res_m.group(1)) if res_m else 0
        height = int(res_m.group(2)) if res_m else 0
        size_m = re.search(r"(\d+(?:\.\d+)?\s*(?:MB|KB|GB|B))", text)
        size = size_m.group(1).replace(" ", " ") if size_m else ""

        detail_url = ("https://applewalls.com" + detail_path) if detail_path else ""
        ld_media = media_by_url.get(detail_url) if detail_url else None
        large_preview = ""
        if ld_media:
            cu = ld_media.get("contentUrl", "")
            if re.search(r"\.(webp|jpg|jpeg|png)(\?|$)", cu, flags=re.I):
                large_preview = cu
        if not large_preview and src:
            large_preview = pick_srcset(srcset, 700) or src

        # 详情页标题（JSON-LD name 是英文，中文展示用卡片标题）
        wallpapers.append({
            "id": wp_id,
            "title": wp_title,
            "resolution": (f"{width} × {height}" if width and height else ""),
            "width": width,
            "height": height,
            "format": fmt,
            "size": size,
            "mediaType": media_type,
            "detailPath": detail_path,
            "detailURL": detail_url,
            "previewURL": pick_srcset(srcset, 700) or src,
            "previewSmallURL": pick_srcset(srcset, 320) or src,
            "largePreviewURL": large_preview,
            "detailOgImage": (ld_media or {}).get("contentUrl", ""),
        })

    # 合集页的计数 / 日期 / 标签
    plain = strip_tags(h)
    count_m = re.search(r"(\d+)\s*(张壁纸|段动态壁纸)", plain)
    count_text = count_m.group(0) if count_m else f"{len(wallpapers)} 张壁纸"
    date_m = re.search(r"(20\d{2}/\d{2}/\d{2})", plain)
    updated = date_m.group(1) if date_m else ""
    formats = sorted({w["format"] for w in wallpapers if w["format"]})
    resolutions = sorted({w["resolution"] for w in wallpapers if w["resolution"]})
    badges = []
    if "HD 原图" in plain:
        badges.append("HD 原图")
    if "4K" in plain:
        badges.append("4K")

    return {
        "title": title,
        "description": description,
        "updated": updated,
        "countText": count_text,
        "formats": formats,
        "resolutions": resolutions,
        "badges": badges,
        "wallpapers": wallpapers,
    }


def main():
    print("Fetching homepage…")
    home = fetch("/zh", "home_zh.html")
    latest_items = parse_home_latest(home)
    print("  latest items:", len(latest_items))

    collections_by_path = {}
    latest_paths = []
    for it in latest_items:
        path = it["url"].replace(BASE, "")
        latest_paths.append(path)

    categories_out = []
    for cat_id, name, icon, path in CATEGORIES:
        print("Category", cat_id, path)
        h = fetch(path, f"cat_{cat_id}.html")
        cards = parse_category(h, cat_id)
        paths = []
        for c in cards:
            p = c["path"]
            if p not in paths:
                paths.append(p)
            if p not in collections_by_path:
                collections_by_path[p] = {
                    "path": p,
                    "slug": p.replace("/zh/wallpapers/", ""),
                    "url": BASE + p,
                    "title": c["title"],
                    "kind": c["kind"],
                    "updated": c["updated"],
                    "coverURL": c["cover"],
                    "categoryIds": [],
                    "categoryNames": [],
                }
            col = collections_by_path[p]
            if cat_id not in col["categoryIds"]:
                col["categoryIds"].append(cat_id)
                col["categoryNames"].append(name)
            # 分类页上的更新日期优先（有的话）
            if c["updated"] and not col.get("updated"):
                col["updated"] = c["updated"]
        categories_out.append({
            "id": cat_id,
            "name": name,
            "icon": icon,
            "path": path,
            "url": BASE + path,
            "collectionPaths": paths,
        })
        print("  collections:", len(paths))

    # 也把「最新」列表里的合集补进合集表（若分类页没抓到）
    for path in latest_paths:
        if path not in collections_by_path:
            collections_by_path[path] = {
                "path": path,
                "slug": path.replace("/zh/wallpapers/", ""),
                "url": BASE + path,
                "title": "",
                "kind": "合集",
                "updated": "",
                "coverURL": "",
                "categoryIds": [],
                "categoryNames": [],
            }

    all_paths = list(collections_by_path.keys())
    print("Total collections:", len(all_paths))

    done = 0
    for path in all_paths:
        col = collections_by_path[path]
        cache_name = "col_" + path.strip("/").replace("/", "_") + ".html"
        h = fetch(path, cache_name)
        detail = parse_collection(h, path)
        col.update(detail)
        if not col.get("title"):
            col["title"] = detail.get("title") or path
        if not col.get("coverURL") and detail["wallpapers"]:
            col["coverURL"] = detail["wallpapers"][0]["previewSmallURL"]
        col["slug"] = path.replace("/zh/wallpapers/", "")
        done += 1
        if done % 20 == 0:
            print(f"  parsed {done}/{len(all_paths)}")

    collections = list(collections_by_path.values())

    # 排序：每个分类按 updated 倒序（或分类页原始顺序），latest 按首页 ItemList 顺序
    latest_set = set(latest_paths)
    latest = []
    for p in latest_paths:
        if p in collections_by_path:
            c = collections_by_path[p]
            latest.append(c["slug"])

    data = {
        "generatedAt": datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=8))).isoformat(timespec="seconds"),
        "source": BASE + "/zh",
        "locale": "zh",
        "notice": "仅包含公开目录元数据与 static.applewalls.com 压缩预览图地址；不含壁纸原图。下载原图请打开 AppleWalls 详情页。",
        "categories": categories_out,
        "latest": latest,
        "collections": collections,
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))

    total_wps = sum(len(c.get("wallpapers", [])) for c in collections)
    with_wp = sum(1 for c in collections if c.get("wallpapers"))
    print(f"Wrote {OUT}: {os.path.getsize(OUT)} bytes")
    print(f"categories={len(categories_out)} collections={len(collections)} nonEmpty={with_wp} wallpapers={total_wps} latest={len(latest)}")


if __name__ == "__main__":
    main()
