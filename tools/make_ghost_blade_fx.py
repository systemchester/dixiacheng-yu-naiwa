#!/usr/bin/env python3
"""鬼斩出刀刀光：把 effect304 hardattackblade1/2 的真透明 PNG 拼成图集。

数据源（用户指定 2026-11-24）：
  素材/xs031光效/xs031-DNF-光效/effect301-370/effect304/
    hardattackblade1.img/{5,0,1,2,3,4}.png
    hardattackblade2.img/{5,0,1,2,3,4}.png
  播放顺序严格按用户给的 5,0,1,2,3,4（不是文件名的 0..5）。

管线规矩：两组 PNG 四角 alpha=0（已实测），真透明直通 Normal，不抠白不反解。

帧位做法：素材自身只提供「刀光形态」，位移交给运行时逐帧跟随奶蛙刀尖，
  因此这里把每帧 alpha 质心居中到统一画布（画布取 GIF 尺寸），Sprite2D.centered
  后 position 直接设为刀尖局部坐标即可让质心落在刀尖。每帧质心/裁剪留档 json。

产出：
  art/fx_ghost_blade1.png / fx_ghost_blade1_frames.tres / fx_ghost_blade1_offsets.json
  art/fx_ghost_blade2.png / fx_ghost_blade2_frames.tres / fx_ghost_blade2_offsets.json
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

import os

ART_LIBRARY = Path(os.environ.get("NAIWA_ART_SOURCE") or (Path(__file__).resolve().parents[2] / "素材"))
BASE = ART_LIBRARY / "xs031光效/xs031-DNF-光效/effect301-370/effect304"
OUT_DIR = Path(__file__).resolve().parent.parent / "art"
PLAY_ORDER = [5, 0, 1, 2, 3, 4]
FPS = 10.0  # 用户拍板：与刀光 GIF 原速一致

GROUPS = (
    ("hardattackblade1.img", (189, 133), "fx_ghost_blade1", "ghost_blade1"),
    ("hardattackblade2.img", (205, 149), "fx_ghost_blade2", "ghost_blade2"),
)


def alpha_centroid(im: Image.Image) -> tuple[float, float]:
    px = im.convert("RGBA").load()
    sx = sy = sw = 0.0
    for y in range(im.height):
        for x in range(im.width):
            w = px[x, y][3]
            if w > 0:
                sx += x * w
                sy += y * w
                sw += w
    return (sx / sw, sy / sw) if sw else (0.0, 0.0)


def build(src_dir: str, canvas: tuple[int, int], stem: str, anim: str) -> None:
    src = BASE / src_dir
    cw, ch = canvas
    sheet = Image.new("RGBA", (cw * len(PLAY_ORDER), ch), (0, 0, 0, 0))
    records: list[dict[str, object]] = []

    for slot, frame_id in enumerate(PLAY_ORDER):
        png = Image.open(src / f"{frame_id}.png").convert("RGBA")
        pc = alpha_centroid(png)
        # 质心居中：png 的 alpha 质心落在画布中心
        ox = int(round(cw / 2.0 - pc[0]))
        oy = int(round(ch / 2.0 - pc[1]))
        sheet.alpha_composite(png, (slot * cw + ox, oy))
        records.append({
            "slot": slot,
            "source": f"{frame_id}.png",
            "png_size": list(png.size),
            "png_centroid": [round(pc[0], 2), round(pc[1], 2)],
            "canvas_offset": [ox, oy],
        })

    sheet.save(OUT_DIR / f"{stem}.png")

    json_out = OUT_DIR / f"{stem}_offsets.json"
    json_out.write_text(json.dumps({
        "canvas": [cw, ch],
        "play_order": PLAY_ORDER,
        "source_dir": str(src),
        "note": "真透明直通Normal；质心居中画布，运行时按刀尖局部坐标逐帧定位",
        "frames": records,
    }, ensure_ascii=False, indent=2), encoding="utf-8")

    lines: list[str] = [
        '[gd_resource type="SpriteFrames" format=3]',
        '',
        f'[ext_resource type="Texture2D" path="res://art/{stem}.png" id="1"]',
        '',
    ]
    for slot in range(len(PLAY_ORDER)):
        lines += [
            f'[sub_resource type="AtlasTexture" id="F{slot}"]',
            'atlas = ExtResource("1")',
            f'region = Rect2({slot * cw}, 0, {cw}, {ch})',
            'filter_clip = true',
            '',
        ]
    frames_block = ",\n".join(
        '\t{\n\t\t"duration": 1.0,\n\t\t"texture": SubResource("F%d")\n\t}' % slot
        for slot in range(len(PLAY_ORDER))
    )
    lines += [
        '[resource]',
        'animations = [{',
        '"frames": [\n' + frames_block + '\n],',
        '"loop": 0,',
        f'"name": &"{anim}",',
        f'"speed": {FPS:.1f}',
        '}]',
    ]
    (OUT_DIR / f"{stem}_frames.tres").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"OK {stem}: sheet={sheet.size} frames={len(PLAY_ORDER)} fps={FPS}")


def main() -> None:
    for args in GROUPS:
        build(*args)


if __name__ == "__main__":
    main()
