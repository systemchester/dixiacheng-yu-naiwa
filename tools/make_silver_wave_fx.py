#!/usr/bin/env python3
"""银光落刃落地冲击波图集：effect304/blast-back.img 黑底序列「反向叠」处理。

- 源帧：按**文件名排序** 0.png(爆闪) → 1.png → 2.png → 3.png → 4.png(消散)。
  （用户 2026-11-24 拍板：他给的特效帧序一律按名称排序，与贴图顺序无关。）
  GIF 原速 10fps（每帧 100ms），各帧尺寸不一（128~203 x 44~65）。
- key_black「反向叠」= 滤色反解成透明底（黑→alpha 0），Normal 渲染。
  口径同 tools/make_awaken_blade_fx.py（觉醒刀光）/ make_earth_lava_fx.py。
- 各帧按反解后 bbox 中心对齐到统一画布 203x65（椭圆爆心=内容中心），
  横排拼图集 → art/fx_silver_wave_seq.png（1015x65）。
- 生成 art/fx_silver_wave_frames.tres（SpriteFrames，blast 动画，10fps 非循环）。

用法：python tools/make_silver_wave_fx.py
"""
import os
import numpy as np
from PIL import Image

from pathlib import Path

ART_LIBRARY = Path(os.environ.get("NAIWA_ART_SOURCE") or (Path(__file__).resolve().parents[2] / "素材"))
SRC = str(ART_LIBRARY / "xs031光效/xs031-DNF-光效/effect301-370/effect304/blast-back.img")
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "art")
FRAME_ORDER = ['0', '1', '2', '3', '4']   # 文件名排序（用户拍板的特效帧序口径）
CANVAS_WH = (203, 65)                      # 全帧最大宽高
FPS = 10.0                                 # GIF 原速


def key_black(rgba: np.ndarray) -> np.ndarray:
    """黑底反解为 RGBA（uint8 HxWx4）=「反向叠」（滤色）。
    eff = rgb*alpha/255；out_alpha = max(eff)，out_color = eff*255/out_alpha。
    黑全透明，亮部保留，Normal 渲染下对暗背景近似滤色效果。"""
    px = rgba.astype(np.float32)
    eff = px[:, :, :3] * (px[:, :, 3:4] / 255.0)
    mx = eff.max(axis=2)
    alpha = np.clip(mx, 0, 255)
    result = np.zeros((*px.shape[:2], 4), dtype=np.uint8)
    mask = alpha > 0.5
    a = np.maximum(alpha[mask], 1.0)
    for ch in range(3):
        result[:, :, ch][mask] = np.clip(eff[:, :, ch][mask] * 255.0 / a, 0, 255).astype(np.uint8)
    result[:, :, 3][mask] = alpha[mask].astype(np.uint8)
    return result


def align_center(rgba: np.ndarray, canvas_wh) -> np.ndarray:
    """把帧内容按非透明像素 bbox 中心平移到画布中心。canvas_wh = (宽, 高)。"""
    cw, ch = canvas_wh
    canvas = np.zeros((ch, cw, 4), dtype=np.uint8)
    a = rgba[:, :, 3]
    ys, xs = np.nonzero(a > 8)
    cy = (ys.min() + ys.max()) / 2.0 if len(ys) else rgba.shape[0] / 2.0
    cx = (xs.min() + xs.max()) / 2.0 if len(xs) else rgba.shape[1] / 2.0
    ox = int(round(cw / 2.0 - cx))
    oy = int(round(ch / 2.0 - cy))
    h, w = rgba.shape[:2]
    dx0, dy0 = max(ox, 0), max(oy, 0)
    dx1, dy1 = min(ox + w, cw), min(oy + h, ch)
    if dx1 > dx0 and dy1 > dy0:
        canvas[dy0:dy1, dx0:dx1] = rgba[dy0 - oy:dy1 - oy, dx0 - ox:dx1 - ox]
    return canvas


def main() -> None:
    frames = []
    for name in FRAME_ORDER:
        img = Image.open(os.path.join(SRC, name + '.png')).convert('RGBA')
        fixed = align_center(key_black(np.array(img)), CANVAS_WH)
        frames.append(fixed)
        keep = int((fixed[:, :, 3] > 8).sum())
        print('frame %s -> canvas %s, visible px %d' % (name, CANVAS_WH, keep))
    strip = np.concatenate(frames, axis=1)
    sheet_path = os.path.join(OUT, 'fx_silver_wave_seq.png')
    Image.fromarray(strip, 'RGBA').save(sheet_path)
    print('saved', sheet_path, strip.shape[1], 'x', strip.shape[0])

    # 生成 SpriteFrames .tres（10fps 非循环）
    w, h = CANVAS_WH
    subs = '\n'.join(
        '[sub_resource type="AtlasTexture" id="F%d"]\natlas = ExtResource("1")\n'
        'region = Rect2(%d, 0, %d, %d)\nfilter_clip = true\n'
        % (i, i * w, w, h) for i in range(len(frames)))
    frame_refs = ', '.join('{"duration": 1.0, "texture": SubResource("F%d")}' % i
                           for i in range(len(frames)))
    tres = ('[gd_resource type="SpriteFrames" format=3]\n\n'
            '[ext_resource type="Texture2D" path="res://art/fx_silver_wave_seq.png" id="1"]\n\n'
            + subs + '\n[resource]\nanimations = [{\n"frames": [' + frame_refs + '],\n'
            '"loop": 0,\n"name": &"blast",\n"speed": ' + str(FPS) + '\n}]\n')
    tres_path = os.path.join(OUT, 'fx_silver_wave_frames.tres')
    open(tres_path, 'w', encoding='utf-8').write(tres)
    print('saved', tres_path)


if __name__ == '__main__':
    main()
