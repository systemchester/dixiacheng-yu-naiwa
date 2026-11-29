#!/usr/bin/env python3
"""血之狂暴起手血光特效：把 effect313 blood-start 的 0-9.png 真透明直通拼成图集。

数据源（用户指定 2026-11-24）：
  素材/xs031光效/xs031-DNF-光效/effect301-370/effect313/blood-start.img/{0..9}.png
  同目录 0.gif = 13 帧参考动图，前 10 帧与 PNG 一一对应，带"血光从左手向右上飘"的逻辑位移。

管线规矩（原始工程 2026-11-22 三规矩）：真透明素材直通，不抠白不反解，Normal 混合。
本批 PNG 四角 alpha=0（已实测），属真透明直通。

帧位做法：
  逐帧用 PNG 的 alpha 质心对齐 GIF 对应帧的可见质心（色键去白底后加权），
  得出每帧在统一画布 CANVAS 内的落点偏移，使播放时重现 GIF 的横向位移。
  画布取 GIF 尺寸 184x144，留档每帧 offset 到 art/fx_blood_burst_offsets.json。

产出：
  art/fx_blood_burst.png          10 帧横排图集 (1840x144)
  art/fx_blood_burst_frames.tres  SpriteFrames (动画名 blood_burst, 10fps, 非循环)
  art/fx_blood_burst_offsets.json 帧位留档（含质心/偏移/画布尺寸）
"""
from __future__ import annotations

import json
import math
import os
from pathlib import Path

from PIL import Image


ART_LIBRARY = Path(os.environ.get("NAIWA_ART_SOURCE") or (Path(__file__).resolve().parents[2] / "素材"))
SRC = ART_LIBRARY / "xs031光效/xs031-DNF-光效/effect301-370/effect313/blood-start.img"
OUT_DIR = Path(__file__).resolve().parent.parent / "art"
N_FRAMES = 10
CANVAS = (184, 144)          # GIF 画布尺寸 = 逻辑坐标系
THRESH = 25                  # GIF 色键阈值（与量取脚本一致）
FPS = 22.0                   # 与 focus 本体动画同帧率（fighter_frames.tres focus speed=22），10 帧约 0.45s 严格同步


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


def visible_centroid(im: Image.Image) -> tuple[float, float]:
    px = im.convert("RGB").load()
    bg = px[0, 0]
    sx = sy = sw = 0.0
    for y in range(im.height):
        for x in range(im.width):
            r, g, b = px[x, y]
            w = max(0, abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2]) - THRESH)
            if w > 0:
                sx += x * w
                sy += y * w
                sw += w
    return (sx / sw, sy / sw) if sw else (0.0, 0.0)


def main() -> None:
    gif = Image.open(SRC / "0.gif")
    cw, ch = CANVAS
    sheet = Image.new("RGBA", (cw * N_FRAMES, ch), (0, 0, 0, 0))
    offsets: list[dict[str, object]] = []

    for i in range(N_FRAMES):
        png = Image.open(SRC / f"{i}.png").convert("RGBA")
        gif.seek(i)
        gframe = gif.convert("RGB")
        pc = alpha_centroid(png)
        gc = visible_centroid(gframe)
        ox = int(round(gc[0] - pc[0]))
        oy = int(round(gc[1] - pc[1]))
        sheet.alpha_composite(png, (i * cw + ox, oy))
        offsets.append({
            "frame": i,
            "png_centroid": [round(pc[0], 2), round(pc[1], 2)],
            "gif_centroid": [round(gc[0], 2), round(gc[1], 2)],
            "canvas_offset": [ox, oy],
        })

    png_out = OUT_DIR / "fx_blood_burst.png"
    sheet.save(png_out)

    json_out = OUT_DIR / "fx_blood_burst_offsets.json"
    json_out.write_text(json.dumps({
        "canvas": [cw, ch],
        "source_gif": str(SRC / "0.gif"),
        "source_png_dir": str(SRC),
        "note": "真透明直通Normal；画布原点=奶蛙左手(SOUL_GRASP_HAND_OFFSET 54,-99)；帧位由GIF质心还原，血光从左手向右上飘",
        "frames": offsets,
    }, ensure_ascii=False, indent=2), encoding="utf-8")

    # SpriteFrames tres（AtlasTexture 每帧占一个 184x144 画布格）
    lines: list[str] = [
        '[gd_resource type="SpriteFrames" format=3]',
        '',
        f'[ext_resource type="Texture2D" path="res://art/fx_blood_burst.png" id="1"]',
        '',
    ]
    for i in range(N_FRAMES):
        lines += [
            f'[sub_resource type="AtlasTexture" id="F{i}"]',
            'atlas = ExtResource("1")',
            f'region = Rect2({i * cw}, 0, {cw}, {ch})',
            'filter_clip = true',
            '',
        ]
    lines.append('[resource]')
    lines.append('animations = [{')
    frames_block = ",\n".join(
        '\t{\n\t\t"duration": 1.0,\n\t\t"texture": SubResource("F%d")\n\t}' % i
        for i in range(N_FRAMES)
    )
    lines.append('"frames": [\n' + frames_block + '\n],')
    lines.append('"loop": 0,')
    lines.append('"name": &"blood_burst",')
    lines.append(f'"speed": {FPS:.1f}')
    lines.append('}]')
    tres_out = OUT_DIR / "fx_blood_burst_frames.tres"
    tres_out.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print(f"OK sheet={sheet.size} frames={N_FRAMES} fps={FPS}")
    print(f"   {png_out.name} / {tres_out.name} / {json_out.name}")
    for o in offsets:
        print(f"   frame {o['frame']}: offset={o['canvas_offset']}  centroid {o['png_centroid']}->{o['gif_centroid']}")


if __name__ == "__main__":
    main()
