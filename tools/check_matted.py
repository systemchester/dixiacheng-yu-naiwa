#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""素材底色查证工具：扫描目录，判定每个图是 真透明 / 白底垫图 / 黑底垫图 / 不透明。

背景：WorkBuddy 查看器复制图片会自动垫白底（真透明 GIF/PNG 复制出来变白底垫图），
DNF 解包素材还有黑底垫的变体。用错处理管线（该直通的抠了白、该抠白的直通）
会导致白边/丢高光/鬼影。本工具只读不写，exit 0=全部真透明，1=存在垫图/不透明。

用法：
  python tools/check_matted.py <目录或文件...>            # 逐个判定
  python tools/check_matted.py <目录> --require-transparent  # 目录必须全真透明（管线防呆）
"""
import sys, os, glob
import numpy as np
from PIL import Image

def classify(path):
    im = Image.open(path)
    rgba = im.convert("RGBA")
    a = np.asarray(rgba).astype(np.int32)
    h, w = a.shape[:2]
    tot = h * w
    alpha = a[:, :, 3]
    opaque = alpha > 250
    transparent = alpha < 10
    n_opaque, n_trans = int(opaque.sum()), int(transparent.sum())
    rgb = a[:, :, :3]
    # 不透明像素里的白/黑占比（看垫底色）
    if n_opaque:
        white = int((opaque & (rgb.min(axis=2) > 240)).sum())
        black = int((opaque & (rgb.max(axis=2) < 40)).sum())
    else:
        white = black = 0
    if n_trans > tot * 0.3 and n_opaque == 0:
        return "真透明(全空)", None
    if n_trans > tot * 0.3:
        return f"真透明(内容{100*n_opaque//tot}%)", None
    if n_opaque > tot * 0.9:
        if white > n_opaque * 0.5:
            return "白底垫图(疑似查看器复制/解包垫白)", "WHITE"
        if black > n_opaque * 0.5:
            return "黑底垫图(解包垫黑)", "BLACK"
        return "不透明(实底图)", "OPAQUE"
    semi = int(((alpha > 10) & (alpha < 251)).sum())
    return f"混合透明(透明{100*n_trans//tot}% 不透明{100*n_opaque//tot}% 半透明{100*semi//tot}%)", None

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    require = "--require-transparent" in sys.argv
    if not args:
        print(__doc__)
        return 2
    files = []
    for p in args:
        files += sorted(glob.glob(p)) if ("*" in p or "?" in p) else ([p] if os.path.isfile(p) else sorted(
            glob.glob(os.path.join(p, "**", "*.png"), recursive=True) + glob.glob(os.path.join(p, "**", "*.gif"), recursive=True)))
    bad = 0
    for f in files:
        try:
            label, kind = classify(f)
        except Exception as e:
            label, kind = f"读取失败: {e}", "ERR"
        mark = "OK  " if kind is None else "!!  "
        if kind is not None:
            bad += 1
        print(f"{mark}{f}  ->  {label}")
    print(f"TOTAL 文件={len(files)} 垫图/不透明={bad}")
    if require and bad:
        print("FAIL 存在垫图/不透明文件，禁止进入直通管线")
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
