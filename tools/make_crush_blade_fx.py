#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""崩山裂地斩 武器特效层资源生成 v5：fx_crush_blade.png + fx_crush_blade_frames.tres

v5（用户 2026-11-22 揭底）：0_frames 的白底帧是查看器复制时自动垫白的产物，
**原路径 `崩山裂地斩/fine-edited_frames/` 本来就是真透明 RGBA** ⇒ 回归最保真
管线：真透明素材原样直通、不抠图不反推（v4 的 key_white+unmatte 对红系精确、
对橙黄高光有轻微精度损失，弃用）。

段划分：charge=frame_000..007(8帧) up0/1/2=008/009/010 fall=011
        land=frame_013..019(7帧，frame_012 不用)。
对齐 v2 继承：方向不动、不镜像，437x200 原画布位置直通图集，tile 512x320 偏移 (38,60)。
挂点表 player.gd CRUSH_FX_PHASE_POS（用户 2026-11-22 F2 手调值）。
运行时普通混合（同崩山击/十字斩）。
"""
from PIL import Image
import numpy as np
import os, sys

from pathlib import Path

ART_LIBRARY = Path(os.environ.get("NAIWA_ART_SOURCE") or (Path(__file__).resolve().parents[2] / "素材"))
SRC = str(ART_LIBRARY / "视频素材/奶蛙/jineng/崩山裂地斩/fine-edited_frames")
OUT_PNG = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "art", "fx_crush_blade.png")
OUT_TRES = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "art", "fx_crush_blade_frames.tres")
CW, CH = 512, 320        # tile 尺寸
CANVAS_W, CANVAS_H = 437, 200
TILE_OFF = (38, 60)      # fx 画布在 tile 内的位置（画布居中：(512-437)//2, (320-200)//2）
FPS = 18.0


def seg_files(prefix, lo, hi):
    return [f"{prefix}_{i:03d}.png" for i in range(lo, hi + 1)]


SEGMENTS = [
    ("charge", seg_files("frame", 0, 7)),
    ("up0",    ["frame_008.png"]),
    ("up1",    ["frame_009.png"]),
    ("up2",    ["frame_010.png"]),
    ("fall",   ["frame_011.png"]),
    ("land",   seg_files("frame", 13, 19)),
]


def main():
    ok = fail = 0
    def chk(label, cond):
        nonlocal ok, fail
        ok += bool(cond); fail += not cond
        print(("PASS " if cond else "FAIL ") + label)

    tiles = []
    for seg, files in SEGMENTS:
        for i, fn in enumerate(files):
            full = os.path.join(SRC, fn)
            im = Image.open(full).convert("RGBA")
            chk(f"{seg}#{i} {fn} 存在", os.path.exists(full))
            chk(f"{seg}#{i} 画布 437x200", im.size == (CANVAS_W, CANVAS_H))
            _a = np.asarray(im)
            _trans = int((_a[:, :, 3] < 10).sum())
            # v5 源为真透明素材：直通，不抠图。断言透明占比 > 50%（防误用白底垫图）
            chk(f"{seg}#{i} 真透明(透明px={_trans})",
                _trans > CANVAS_W * CANVAS_H // 2)
            tile = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
            tile.alpha_composite(im, TILE_OFF)  # 原画布位置原样进 tile，无归一/无镜像
            a = np_tile_bbox(tile)
            chk(f"{seg}#{i} 内容在画布内 {a}", a is not None)
            tiles.append(tile)

    sheet = Image.new("RGBA", (CW * len(tiles), CH), (0, 0, 0, 0))
    for i, t in enumerate(tiles):
        sheet.alpha_composite(t, (i * CW, 0))
    sheet.save(OUT_PNG)
    chk(f"拼图尺寸={sheet.size} (期望 {(CW*len(tiles), CH)})", sheet.size == (CW * len(tiles), CH))

    # SpriteFrames tres（动画段顺序同拼图）
    lines = ['[gd_resource type="SpriteFrames" format=3]', '',
             '[ext_resource type="Texture2D" path="res://art/fx_crush_blade.png" id="1"]', '']
    for idx in range(len(tiles)):
        lines += [f'[sub_resource type="AtlasTexture" id="T{idx}"]',
                  'atlas = ExtResource("1")',
                  f'region = Rect2({idx * CW}, 0, {CW}, {CH})',
                  'filter_clip = true', '']
    lines += ['[resource]', 'animations = [']
    anim_strs = []
    k = 0
    for seg, files in SEGMENTS:
        n = len(files)
        frame_lines = ",\n".join(
            '{\n"duration": 1.0,\n"texture": SubResource("T%d")\n}' % i for i in range(k, k + n))
        k += n
        loop = "1" if seg == "charge" else "0"
        anim_strs.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %s\n}'
                         % (frame_lines, loop, seg, FPS))
    lines.append(',\n'.join(anim_strs))
    lines.append(']')
    with open(OUT_TRES, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    chk("tres 写出", os.path.exists(OUT_TRES))

    print(f"TOTAL pass={ok} fail={fail}")
    return 0 if fail == 0 else 1


def np_tile_bbox(tile):
    a = np.asarray(tile)[:, :, 3] > 10
    ys, xs = np.nonzero(a)
    if len(xs) == 0:
        return None
    return (int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max()))


if __name__ == "__main__":
    sys.exit(main())
