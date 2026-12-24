#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成原创 1024x1024 AppleWalls App 图标（纯几何渐变风格，不使用任何 Apple 官方 Logo）。"""
import math
import os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "Resources", "Assets.xcassets", "AppIcon.appiconset")
OUT = os.path.join(OUT_DIR, "AppIcon-1024.png")

S = 2048  # 2x supersample
W = H = S


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(len(a)))


def vgrad(size, top, bottom):
    w, h = size
    img = Image.new("RGB", size)
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        c = lerp(top, bottom, t)
        for x in range(w):
            px[x, y] = c
    return img


def diag_grad(size, c1, c2, c3=None):
    w, h = size
    img = Image.new("RGB", size)
    px = img.load()
    for y in range(h):
        for x in range(w):
            t = (x / max(1, w - 1) * 0.45 + y / max(1, h - 1) * 0.55)
            if c3 is None:
                c = lerp(c1, c2, t)
            else:
                c = lerp(c1, c2, t * 2) if t < 0.5 else lerp(c2, c3, (t - 0.5) * 2)
            px[x, y] = c
    return img


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius=radius, fill=255)
    return m


def card(size, radius, top, bottom):
    img = diag_grad(size, top, lerp(top, bottom, 0.5), bottom)
    img.putalpha(rounded_mask(size, radius))
    return img


def paste_with_shadow(base, layer, pos, shadow_blur=60, shadow_offset=(0, 26), shadow_alpha=150):
    sh = Image.new("RGBA", base.size, (0, 0, 0, 0))
    alpha = layer.split()[-1]
    black = Image.new("RGBA", layer.size, (8, 10, 30, shadow_alpha))
    sh.paste(black, (pos[0] + shadow_offset[0], pos[1] + shadow_offset[1]), alpha)
    sh = sh.filter(ImageFilter.GaussianBlur(shadow_blur))
    base.alpha_composite(sh)
    base.alpha_composite(layer, pos)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)

    # 背景：深夜蓝到深靛紫的渐变 + 中央暖色光晕
    bg = vgrad((W, H), (16, 20, 52), (44, 22, 84)).convert("RGBA")
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([W * 0.18, H * 0.10, W * 0.86, H * 0.78], fill=(255, 140, 90, 70))
    glow = glow.filter(ImageFilter.GaussianBlur(260))
    bg.alpha_composite(glow)
    glow2 = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd2 = ImageDraw.Draw(glow2)
    gd2.ellipse([W * 0.40, H * 0.42, W * 0.98, H * 0.98], fill=(90, 120, 255, 80))
    glow2 = glow2.filter(ImageFilter.GaussianBlur(240))
    bg.alpha_composite(glow2)

    # 后面的两张卡片（旋转）
    back = card((760, 1240), 150, (255, 176, 84), (255, 96, 140)).rotate(14, expand=True, resample=Image.BICUBIC)
    mid = card((760, 1240), 150, (64, 220, 210), (58, 120, 255)).rotate(-9, expand=True, resample=Image.BICUBIC)

    paste_with_shadow(bg, back, (int(W * 0.30), int(H * 0.115)), shadow_blur=70, shadow_alpha=130)
    paste_with_shadow(bg, mid, (int(W * 0.135), int(H * 0.16)), shadow_blur=70, shadow_alpha=150)

    # 主卡片：紫到靛蓝渐变，内嵌极简「日落山峦」壁纸画面
    cw, ch, cr = 800, 1320, 170
    front = diag_grad((cw, ch), (250, 108, 170), (150, 96, 255), (58, 78, 235)).convert("RGBA")
    mask = Image.new("L", (cw, ch), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, cw - 1, ch - 1], radius=cr, fill=255)

    scene = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    sd = ImageDraw.Draw(scene)
    # 太阳
    sd.ellipse([cw * 0.47, ch * 0.20, cw * 0.73, ch * 0.20 + cw * 0.26], fill=(255, 226, 150, 235))
    # 远山
    sd.polygon([(0, ch * 0.62), (cw * 0.28, ch * 0.44), (cw * 0.54, ch * 0.64),
                (cw * 0.78, ch * 0.46), (cw, ch * 0.60), (cw, ch), (0, ch)], fill=(84, 58, 190, 220))
    # 近山
    sd.polygon([(0, ch * 0.78), (cw * 0.30, ch * 0.60), (cw * 0.60, ch * 0.80),
                (cw * 0.86, ch * 0.65), (cw, ch * 0.74), (cw, ch), (0, ch)], fill=(36, 30, 120, 245))

    front.alpha_composite(scene)
    # 卡片内高光描边
    border = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    bd = ImageDraw.Draw(border)
    bd.rounded_rectangle([6, 6, cw - 7, ch - 7], radius=cr - 6, outline=(255, 255, 255, 90), width=8)
    front.alpha_composite(border)
    front.putalpha(mask)

    # 轻微旋转主卡片
    front_rot = front.rotate(-2.5, expand=True, resample=Image.BICUBIC)
    paste_with_shadow(bg, front_rot, (int(W * 0.152), int(H * 0.135)), shadow_blur=90, shadow_offset=(0, 40), shadow_alpha=170)

    # 底部细腻高光
    final = bg.convert("RGB").resize((1024, 1024), Image.LANCZOS)
    final.save(OUT, "PNG")
    print("saved", OUT, os.path.getsize(OUT))


if __name__ == "__main__":
    main()
