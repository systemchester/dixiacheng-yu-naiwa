# -*- coding: utf-8 -*-
"""崩山裂地斩落地岩浆特效资源转换。

混合模式约定（用户 2026-11-22 定名）：
  白底特效「正向叠」= 正片叠底 Multiply → 抠白转透明（key_white）+ Normal 渲染；
  黑底特效「反向叠」= 滤色 Screen → 黑即透明、亮部反解（key_black）+ Normal 渲染。
  通道运算必须 int32（int16 会溢出回绕，红色变墨绿，2026-11-21 已踩坑）。

基底（用户 2026-11-22 重新导出 素材/.../崩山裂地斩/基底/frame_000-010.png，
替代旧 lava_base.gif——旧版 2-5 帧是「白底套黑底」，抠白后留下不透明黑块）：
  000/001/006-010 白底 → key_white（正向叠）
  002-005 纯黑底红环 → key_black（反向叠）：黑晕全透明，只留亮部
源留档：art/fx_official_gif_src/lava_base_frames/

其余源 gif（白底，已留档 art/fx_official_gif_src/）：
  lava_rock.gif       39x31  5帧   抛石（循环）
  lava_pillar1a/1b   108x135 7帧   血柱1：a=描边层打底，b=实心层压上，完全重叠合成
  lava_pillar2a/2b    88x181 7帧   血柱2：同上

产物：
  art/fx_lava_base.png     + fx_lava_base_frames.tres    anim "default" 10fps 不循环
  art/fx_lava_rock.png     + fx_lava_rock_frames.tres    anim "default" 10fps 循环
  art/fx_lava_pillar1.png  + fx_lava_pillar1_frames.tres anim "default" 10fps 不循环
  art/fx_lava_pillar2.png  + fx_lava_pillar2_frames.tres anim "default" 10fps 不循环
"""
from PIL import Image, ImageSequence
import numpy as np
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'art', 'fx_official_gif_src')
BASE_SRC = os.path.join(SRC, 'lava_base_frames')
OUT = os.path.join(ROOT, 'art')


def key_white(rgb: np.ndarray) -> np.ndarray:
    """白底反解为 RGBA（uint8 HxWx4）=「正向叠」。近白（min>=250）视为底色直接置全透明。"""
    px = rgb.astype(np.int32)
    mn = px.min(axis=2)
    alpha = np.where(mn >= 250, 0, 255 - mn)
    result = np.zeros((*px.shape[:2], 4), dtype=np.uint8)
    mask = alpha > 0
    a = alpha[mask]
    for ch in range(3):
        true_c = (px[:, :, ch][mask] - (255 - a)) * 255 // a
        result[:, :, ch][mask] = np.clip(true_c, 0, 255).astype(np.uint8)
    result[:, :, 3][mask] = alpha[mask].astype(np.uint8)
    return result


def key_black(rgba: np.ndarray) -> np.ndarray:
    """黑底反解为 RGBA（uint8 HxWx4）=「反向叠」（滤色）。
    先按 over-black 合成有效色 eff = rgb*alpha/255（不透明黑与透明黑同为 0），
    out_alpha = max(eff)，out_color = eff*255/out_alpha——黑全透明，亮部保留，
    Normal 渲染下对暗背景近似滤色效果。"""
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


def decode_gif(name):
    im = Image.open(os.path.join(SRC, name))
    return [np.asarray(f.convert('RGB')) for f in ImageSequence.Iterator(im)]


def compose(base_rgba, solid_rgba):
    """实心层 normal 混合压在描边层上（slam 气浪同款叠序）。两画布同尺寸。"""
    assert base_rgba.shape == solid_rgba.shape, '画布不一致'
    out = base_rgba.copy()
    sa = solid_rgba[:, :, 3:4].astype(np.float32) / 255.0
    out[:, :, :3] = np.clip(solid_rgba[:, :, :3] * sa + out[:, :, :3] * (1.0 - sa), 0, 255).astype(np.uint8)
    out[:, :, 3:] = np.clip(sa * 255.0 + out[:, :, 3:] * (1.0 - sa), 0, 255).astype(np.uint8)
    return out


def write_sheet(png_name, rgba_frames):
    n, h, w = len(rgba_frames), rgba_frames[0].shape[0], rgba_frames[0].shape[1]
    strip = np.concatenate(rgba_frames, axis=1)
    Image.fromarray(strip, 'RGBA').save(os.path.join(OUT, png_name))
    return (w * n, h)


def write_tres(tres_name, png_name, n, w, h, loop):
    lines = ['[gd_resource type="SpriteFrames" format=3]', '',
             '[ext_resource type="Texture2D" path="res://art/%s" id="1"]' % png_name, '']
    for i in range(n):
        lines += ['[sub_resource type="AtlasTexture" id="F%d"]' % i,
                  'atlas = ExtResource("1")',
                  'region = Rect2(%d, 0, %d, %d)' % (i * w, w, h),
                  'filter_clip = true', '']
    body = ', '.join('{"duration": 1.0, "texture": SubResource("F%d")}' % i for i in range(n))
    lines += ['[resource]', 'animations = [{', '"frames": [%s],' % body,
              '"loop": %d,' % (1 if loop else 0),
              '"name": &"default",', '"speed": 10.0', '}]', '']
    open(os.path.join(OUT, tres_name), 'w', encoding='utf-8').write('\n'.join(lines))


checks = []


def chk(label, ok):
    checks.append(ok)
    print(('PASS' if ok else 'FAIL'), label)


def visible_stats(rgba):
    a = rgba[:, :, 3]
    vis = rgba[a > 60]
    reds = int(((vis[:, 0] > 120) & (vis[:, 0] > vis[:, 1] + 40) & (vis[:, 0] > vis[:, 2] + 40)).sum())
    return int((a > 60).sum()), reds


def process_simple(name, n_frames, size, png, tres, loop, red_min):
    frames = decode_gif(name)
    chk('%s %d帧 %dx%d' % (name, n_frames, size[0], size[1]),
        len(frames) == n_frames and all(f.shape[:2] == (size[1], size[0]) for f in frames))
    rgba_frames = [key_white(f) for f in frames]
    sz = write_sheet(png, rgba_frames)
    write_tres(tres, png, n_frames, size[0], size[1], loop)
    chk('%s sheet %s' % (png, sz), sz == (size[0] * n_frames, size[1]))
    corners = [rgba_frames[0][0, 0, 3], rgba_frames[0][0, -1, 3],
               rgba_frames[0][-1, 0, 3], rgba_frames[0][-1, -1, 3]]
    chk('%s 四角透明' % name, max(corners) == 0)
    vis_all = sum(visible_stats(f)[0] for f in rgba_frames)
    chk('%s 可见像素(%d)' % (name, vis_all), vis_all > 200)
    if red_min:
        reds = sum(visible_stats(f)[1] for f in rgba_frames)
        chk('%s 可见红色像素(%d)' % (name, reds), reds > red_min)
    return rgba_frames


# --- 基底（暗灰裂纹+红色高光；新导出：002-005 黑底红环走反向叠，其余白底走正向叠） ---
BLACK_FRAMES = {2, 3, 4, 5}   # 用户指定：002-005 纯黑底反向叠，其余正向叠
base_frames = []
base_ok = True
for i in range(11):
    p = os.path.join(BASE_SRC, 'frame_%03d.png' % i)
    im = Image.open(p).convert('RGBA')
    chk('基底 frame_%03d 445x166' % i, im.size == (445, 166))
    a = np.asarray(im)
    alpha = a[:, :, 3]
    rgb = a[:, :, :3].astype(np.int32)
    opq = (alpha > 200)
    corner_opq = max(alpha[2, 2], alpha[2, -3], alpha[-3, 2], alpha[-3, -3])
    if i in BLACK_FRAMES:
        # 反向叠：四角应为黑（透明或不透明黑均可），key_black 处理
        corner_dark = rgb[2, 2].max() < 40 and rgb[-3, -3].max() < 40
        chk('基底 frame_%03d 黑底(四角暗)' % i, corner_dark)
        out = key_black(a)
        # 反向叠后不得残留不透明黑（max<40 的像素 alpha 必须为 0）
        resid = int(((out[:, :, 3] > 100) & (out[:, :, :3].max(axis=2) < 40)).sum())
        chk('基底 frame_%03d 反向叠无残黑(%d)' % (i, resid), resid == 0)
    else:
        # 正向叠：四角应为白底
        chk('基底 frame_%03d 白底(四角亮)' % i, corner_opq > 200 and rgb[2, 2].min() > 220)
        out = key_white(np.asarray(im.convert('RGB')))
        resid = int(((out[:, :, 3] > 100) & (out[:, :, :3].min(axis=2) > 230)).sum())
        chk('基底 frame_%03d 正向叠无残白(%d)' % (i, resid), resid == 0)
    vis = int((out[:, :, 3] > 60).sum())
    chk('基底 frame_%03d 可见像素(%d)' % (i, vis), vis > 50)
    base_frames.append(out)

sz = write_sheet('fx_lava_base.png', base_frames)
write_tres('fx_lava_base_frames.tres', 'fx_lava_base.png', 11, 445, 166, loop=False)
chk('基底 sheet %s' % (sz,), sz == (445 * 11, 166))

# --- 抛石（暗红小石头） ---
process_simple('lava_rock.gif', 5, (39, 31), 'fx_lava_rock.png',
               'fx_lava_rock_frames.tres', loop=True, red_min=30)

# --- 血柱1 / 血柱2：a=描边层打底，b=实心层压上，完全重叠合成 ---
def process_pillar(a_name, b_name, n_frames, size, png, tres):
    fa = [key_white(f) for f in decode_gif(a_name)]
    fb = [key_white(f) for f in decode_gif(b_name)]
    chk('%s/%s 各%d帧 %dx%d' % (a_name, b_name, n_frames, size[0], size[1]),
        len(fa) == n_frames and len(fb) == n_frames
        and all(f.shape[:2] == (size[1], size[0]) for f in fa + fb))
    comp = [compose(a, b) for a, b in zip(fa, fb)]
    sz = write_sheet(png, comp)
    write_tres(tres, png, n_frames, size[0], size[1], loop=False)
    chk('%s sheet %s' % (png, sz), sz == (size[0] * n_frames, size[1]))
    # 合成有效性：叠合后 alpha 必须 ≥ 实心层单独 alpha
    ok_alpha = all((c[:, :, 3] >= b[:, :, 3]).all() for c, b in zip(comp, fb))
    chk('%s 叠合alpha≥实心层' % png, ok_alpha)
    vis_all, reds = 0, 0
    for f in comp:
        v, r = visible_stats(f)
        vis_all += v
        reds += r
    chk('%s 可见红色像素(%d)' % (png, reds), reds > 300)
    corners = [comp[0][0, 0, 3], comp[0][0, -1, 3], comp[0][-1, 0, 3], comp[0][-1, -1, 3]]
    chk('%s 四角透明' % png, max(corners) == 0)


process_pillar('lava_pillar1a.gif', 'lava_pillar1b.gif', 7, (108, 135),
               'fx_lava_pillar1.png', 'fx_lava_pillar1_frames.tres')
process_pillar('lava_pillar2a.gif', 'lava_pillar2b.gif', 7, (88, 181),
               'fx_lava_pillar2.png', 'fx_lava_pillar2_frames.tres')

print('TOTAL pass=%d fail=%d' % (sum(checks), len(checks) - sum(checks)))
