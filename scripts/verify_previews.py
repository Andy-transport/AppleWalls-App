#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""用 HEAD 请求批量验证 catalog.json 中所有不重复预览图 URL 是否可访问（仅预览图，不下载原图）。"""
import concurrent.futures
import json
import os
import time
import urllib.error
import urllib.request
from collections import Counter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CATALOG = os.path.join(ROOT, "Resources", "catalog.json")
OUT = os.path.join(ROOT, "scripts", "preview_verification.json")
UA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"


def check(url):
    req = urllib.request.Request(url, method="HEAD", headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return url, r.status, r.headers.get("Content-Type", ""), r.headers.get("Content-Length", "")
    except urllib.error.HTTPError as e:
        return url, e.code, "", ""
    except Exception as e:  # noqa: BLE001
        return url, -1, str(e)[:80], ""


def main():
    with open(CATALOG, encoding="utf-8") as f:
        data = json.load(f)
    urls = []
    seen = set()
    for c in data["collections"]:
        for w in c["wallpapers"]:
            for key in ("previewURL", "previewSmallURL", "largePreviewURL"):
                u = w.get(key, "")
                if u and u.startswith("https://static.applewalls.com/") and u not in seen:
                    seen.add(u)
                    urls.append(u)
    print("unique preview URLs:", len(urls))
    results = []
    status_counter = Counter()
    t0 = time.time()
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as ex:
        for i, res in enumerate(ex.map(check, urls)):
            results.append({"url": res[0], "status": res[1], "contentType": res[2], "contentLength": res[3]})
            status_counter[res[1]] += 1
            if (i + 1) % 100 == 0:
                print(f"  checked {i + 1}/{len(urls)}  {dict(status_counter)}  {time.time() - t0:.0f}s", flush=True)
            time.sleep(0.02)
    ok = sum(1 for r in results if r["status"] == 200)
    summary = {
        "checkedAt": time.strftime("%Y-%m-%dT%H:%M:%S%z"),
        "uniquePreviewURLs": len(urls),
        "ok200": ok,
        "failed": [r for r in results if r["status"] != 200][:50],
        "statusCounts": {str(k): v for k, v in status_counter.items()},
    }
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"summary": summary, "results": results}, f, ensure_ascii=False, indent=1)
    print("SUMMARY:", json.dumps(summary["statusCounts"], ensure_ascii=False), "ok200=", ok, "/", len(urls))
    print("wrote", OUT)


if __name__ == "__main__":
    main()
