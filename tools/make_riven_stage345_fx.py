#!/usr/bin/env python3
"""二次觉醒·三四五阶段 52 帧（用户 2026-11-25 自创自由序列成品）。

数据源：
  素材/视频素材/奶蛙/jineng/二觉大奶狗/3狗站立阶段/三四五.png
    3072x4608 RGBA，6 列 x 9 行网格，每格 512x512，行优先。
    54 格中末行后 2 格为空（row8col4/col5）→ 输出 52 实帧。
    真透明二值 alpha（0/255），与一二.png 同管线，真透明直通。

结构（52 帧，普通混合）：
  0-5    变身过渡：白线稿蛙 → 淡金半透 → 金蛙渐显（row0 bbox 六格全同，为变色序列）
  6-17   金蛙站立/抱胸蓄力动作
  18-23  蛙 → 金色螺旋风暴条带团（变身）
  24-29  金球 + 椭圆轨道环 + 顶火舌 + 尘裙
  30-47  龙卷风三档渐大 + 持续 + 尘土底座
  48-51  龙卷收尾 → 收成金球 → 星形爆 → 大白爆闪（末帧定格爆开最盛）

处理：每格 512x512 LANCZOS 缩至 384x384（对齐一二阶段 allinone 画布口径）；
真透明直通不调色；脚底实测蛙期 bbox bottom≈421、龙卷期≈412-416（波动≤10px），
引擎侧锚点按蛙期 421 对齐（fx 容器 y=-124，Player 原点=脚底/地面）。
播出口径：52 帧 @30fps = 1.7333s（fps 未单独拍板，默认与一二阶段 30fps 一致，
用户 2026-11-25 说"先做起来试试看"）。
触发：二阶段（allinone 24帧@30fps）倒数第三帧（帧21，elapsed=0.7s）起播，
层级在 allinone（z15）下方 z14，普通混合。

产出：
  art/fx_riven_stage345.png          52 帧横排图集（19968x384）
  art/fx_riven_stage345_frames.tres  SpriteFrames（riven_stage345, 30fps, 非循环）
  art/fx_riven_stage345_offsets.json 帧位留档（记录源格与 bbox）
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

import os

ART_LIBRARY = Path(os.environ.get("NAIWA_ART_SOURCE") or (Path(__file__).resolve().parents[2] / "素材"))
SRC = ART_LIBRARY / "视频素材/奶蛙/jineng/二觉大奶狗/3狗站立阶段/三四五.png"
OUT_DIR = Path(__file__).resolve().parent.parent / "art"

COLS, ROWS, CELL = 6, 9, 512
CANVAS = 384
FPS = 30.0


def main() -> None:
    sheet = Image.open(SRC).convert("RGBA")
    assert sheet.size == (COLS * CELL, ROWS * CELL), f"unexpected sheet size {sheet.size}"

    frames: list[Image.Image] = []
    offsets: list[dict[str, object]] = []
    for r in range(ROWS):
        for c in range(COLS):
            cell = sheet.crop((c * CELL, r * CELL, (c + 1) * CELL, (r + 1) * CELL))
            bbox = cell.getchannel("A").getbbox()
            if bbox is None:
                offsets.append({"source": f"row{r}col{c}", "skipped": "空帧"})
                continue
            small = cell.resize((CANVAS, CANVAS), Image.LANCZOS)
            frames.append(small)
            sbb = small.getchannel("A").getbbox()
            offsets.append({
                "frame": len(frames) - 1,
                "source": f"row{r}col{c}",
                "size": [CANVAS, CANVAS],
                "bbox": list(sbb) if sbb else None,
                "foot_bottom_384": sbb[3] if sbb else None,
            })

    n = len(frames)
    out_cols = 8
    out_rows = (n + out_cols - 1) // out_cols
    out = Image.new("RGBA", (CANVAS * out_cols, CANVAS * out_rows), (0, 0, 0, 0))
    for i, im in enumerate(frames):
        orow, ocol = divmod(i, out_cols)
        out.alpha_composite(im, (ocol * CANVAS, orow * CANVAS))
    png_out = OUT_DIR / "fx_riven_stage345.png"
    out.save(png_out)

    lines: list[str] = [
        '[gd_resource type="SpriteFrames" format=3]',
        '',
        '[ext_resource type="Texture2D" path="res://art/fx_riven_stage345.png" id="1"]',
        '',
    ]
    for i in range(n):
        orow, ocol = divmod(i, out_cols)
        lines += [
            f'[sub_resource type="AtlasTexture" id="F{i}"]',
            'atlas = ExtResource("1")',
            f'region = Rect2({ocol * CANVAS}, {orow * CANVAS}, {CANVAS}, {CANVAS})',
            'filter_clip = true',
            '',
        ]
    lines.append('[resource]')
    lines.append('animations = [{')
    frames_block = ",\n".join(
        '\t{\n\t\t"duration": 1.0,\n\t\t"texture": SubResource("F%d")\n\t}' % i
        for i in range(n)
    )
    lines.append('"frames": [\n' + frames_block + '\n],')
    lines.append('"loop": 0,')
    lines.append('"name": &"riven_stage345",')
    lines.append(f'"speed": {FPS}')
    lines.append('}]')
    tres_out = OUT_DIR / "fx_riven_stage345_frames.tres"
    tres_out.write_text("\n".join(lines) + "\n", encoding="utf-8")

    doc = {
        "source": str(SRC),
        "note": "三四五阶段 52 帧（用户 2026-11-25 自创）：变身0-5/金蛙6-17/风暴18-23/"
                "金球轨道24-29/龙卷30-47/收尾爆开48-51；@30fps=1.7333s（fps 未单独拍板，"
                "默认对齐一二阶段 30fps）；512 网格 LANCZOS 缩 384；真透明直通；"
                "普通混合 z14 在 allinone(z15) 下方；从 allinone 帧21(elapsed 0.7s)起播；"
                "锚点按蛙期脚底 421 对齐（容器 y=-124，Player 原点=脚底）",
        "canvas": [CANVAS, CANVAS], "n_frames": n, "fps": FPS,
        "grid": [COLS, ROWS], "src_cell": CELL,
        "frames": offsets,
    }
    json_out = OUT_DIR / "fx_riven_stage345_offsets.json"
    json_out.write_text(json.dumps(doc, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"OK riven_stage345: canvas=({CANVAS},{CANVAS}) frames={n} fps={FPS} -> {png_out.name} / {tres_out.name}")
    feet = [o["foot_bottom_384"] for o in offsets if "foot_bottom_384" in o]
    print(f"foot_bottom_384 min={min(feet)} max={max(feet)}")


if __name__ == "__main__":
    main()
