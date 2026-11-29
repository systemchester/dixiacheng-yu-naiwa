#!/usr/bin/env python3
"""二次觉醒·一二阶段合并 24 帧（用户 2026-11-25 自创自由序列成品，替代旧 spherebirth+sphere 两段）。

数据源：
  素材/视频素材/奶蛙/jineng/二觉大奶狗/2球阶段/一二.png
    3072x2048 RGBA，6 列 x 4 行网格，每格 512x512，行优先帧序 0-23。
    真透明二值 alpha（0/255，无中间值），背景全透、内容全不透明——真透明直通管线。

结构（用户自创叙事弧线）：
  帧 0-11   金色尘烟出现、扩散、聚拢成环收球（阶段1：聚球）
  帧 12-21  实心金球成形、条纹高光、底部尘土垫座持续（阶段2：球体）
  帧 22-23  星形爆开 → 全屏大白爆闪（阶段3 开头：爆炸，阶段3-5 演出后续再做）

处理：每格 512x512 LANCZOS 缩至 384x384（对齐旧 fx_riven_spherebirth 画布口径，
BODY_CENTER 等锚点沿用）；真透明直通不调色不重对齐（网格实测内容居中，不跨格）。
播出口径：24 帧 @30fps = 0.8s 一气呵成（用户 2026-11-25 拍板 30fps）。

产出（替代旧 fx_riven_spherebirth/sphere 双层引用，旧文件留档不删）：
  art/fx_riven_sphere_allinone.png          24 帧横排图集（9216x384）
  art/fx_riven_sphere_allinone_frames.tres  SpriteFrames（riven_sphere_allinone, 30fps, 非循环）
  art/fx_riven_sphere_allinone_offsets.json 帧位留档
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

import os

ART_LIBRARY = Path(os.environ.get("NAIWA_ART_SOURCE") or (Path(__file__).resolve().parents[2] / "素材"))
SRC = ART_LIBRARY / "视频素材/奶蛙/jineng/二觉大奶狗/2球阶段/一二.png"
OUT_DIR = Path(__file__).resolve().parent.parent / "art"

COLS, ROWS = 6, 4
CELL = 512          # 源网格
CANVAS = 384        # 输出画布（=旧 spherebirth 口径）
FPS = 30.0
N = COLS * ROWS     # 24


def main() -> None:
    sheet = Image.open(SRC).convert("RGBA")
    assert sheet.size == (CELL * COLS, CELL * ROWS), f"unexpected sheet size {sheet.size}"

    out = Image.new("RGBA", (CANVAS * COLS, CANVAS * ROWS), (0, 0, 0, 0))
    offsets: list[dict[str, object]] = []
    for i in range(N):
        r, c = divmod(i, COLS)
        cell = sheet.crop((c * CELL, r * CELL, (c + 1) * CELL, (r + 1) * CELL))
        cell = cell.resize((CANVAS, CANVAS), Image.LANCZOS)
        out.alpha_composite(cell, (c * CANVAS, r * CANVAS))
        bbox = cell.getchannel("A").getbbox()
        offsets.append({
            "frame": i,
            "source": f"row{r}col{c}",
            "size": [CANVAS, CANVAS],
            "bbox": list(bbox) if bbox else None,
        })

    png_out = OUT_DIR / "fx_riven_sphere_allinone.png"
    out.save(png_out)

    lines: list[str] = [
        '[gd_resource type="SpriteFrames" format=3]',
        '',
        '[ext_resource type="Texture2D" path="res://art/fx_riven_sphere_allinone.png" id="1"]',
        '',
    ]
    for i in range(N):
        r, c = divmod(i, COLS)
        lines += [
            f'[sub_resource type="AtlasTexture" id="F{i}"]',
            'atlas = ExtResource("1")',
            f'region = Rect2({c * CANVAS}, {r * CANVAS}, {CANVAS}, {CANVAS})',
            'filter_clip = true',
            '',
        ]
    lines.append('[resource]')
    lines.append('animations = [{')
    frames_block = ",\n".join(
        '\t{\n\t\t"duration": 1.0,\n\t\t"texture": SubResource("F%d")\n\t}' % i
        for i in range(N)
    )
    lines.append('"frames": [\n' + frames_block + '\n],')
    lines.append('"loop": 0,')
    lines.append('"name": &"riven_sphere_allinone",')
    lines.append(f'"speed": {FPS}')
    lines.append('}]')
    tres_out = OUT_DIR / "fx_riven_sphere_allinone_frames.tres"
    tres_out.write_text("\n".join(lines) + "\n", encoding="utf-8")

    doc = {
        "source": str(SRC),
        "note": "一二阶段合并 24 帧（用户 2026-11-25 自创自由序列成品）："
                "聚球0-11+球体12-21+爆开22-23，@30fps=0.8s；"
                "512x512 网格 LANCZOS 缩至 384x384（对齐旧 spherebirth 画布口径）；"
                "真透明直通不调色；替代旧 spherebirth+sphere 双层，旧文件留档不引用",
        "canvas": [CANVAS, CANVAS], "n_frames": N, "fps": FPS,
        "grid": [COLS, ROWS], "src_cell": CELL,
        "frames": offsets,
    }
    json_out = OUT_DIR / "fx_riven_sphere_allinone_offsets.json"
    json_out.write_text(json.dumps(doc, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"OK riven_sphere_allinone: canvas=({CANVAS},{CANVAS}) frames={N} fps={FPS} -> {png_out.name} / {tres_out.name}")
    empty = [o["frame"] for o in offsets if o["bbox"] is None]
    if empty:
        print(f"WARNING empty frames: {empty}")


if __name__ == "__main__":
    main()
