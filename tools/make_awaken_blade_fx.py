# -*- coding: utf-8 -*-
"""觉醒挂刀特效资源转换。

素材（用户提供 2026-11-22）：
  素材/视频素材/奶蛙/jineng/觉醒/觉醒刀.png   43x160 已透明底 → 刀本体（Normal 渲染）
  素材/xs031光效/.../effect319/sword-dodge.img/4~8.png
        4~6: 128x187 / 7~8: 51x169，黑底不透明（7/8 是裁剪帧）
        → 生成闪光序列：key_black（黑底特效「反向叠」= 滤色反解成透明底 + Normal 渲染，
          与 make_earth_lava_fx.py 同款，用户 2026-11-22 定名约定）
        → 播放顺序按素材原序 4→8（爆闪开场→显出刀形→红轮廓收敛）；
          各帧尺寸不一且 7/8 被裁剪，按内容 bbox 中心对齐到统一画布。

产物：
  art/fx_awaken_blade.png       刀本体单图（直接拷贝）
  art/fx_awaken_flash.png       闪光 5 帧横排图集（统一 128x187 画布）
  art/fx_awaken_flash_frames.tres  anim "default" 10fps 不循环
  art/fx_awaken_mark.png        敌人标记 4 帧横排图集（80x94）
  art/fx_awaken_mark_frames.tres   anim "default" 10fps 循环
        （挂刀 buff 命中敌人时叠在敌人身上，循环播放、最长 15s，用户 2026-11-22 拍板）
  art/fx_awaken_change_n/d.png + _frames.tres   拔刀蓄力段(F135x3)刀位特效：n 透明底正向叠 +
        d 黑底 key_black 反向叠，各 3 帧统一画布 256x232，18fps 与本体同步
  art/fx_awaken_slash_n/d.png + _frames.tres    劈砍段(F138~140)面前特效：n 3 帧 + d 4 帧，
        统一画布 266x167，18fps（d 多 1 帧自然长一拍，播完自毁）
        （用户 2026-11-22：n 组源已是透明底直接用；d 组黑底走反向叠）
  熔岩冲天迸发段（2026-11-22 用户授权按素材库自主组装，规则：透明图普通叠加/白底正向叠/黑底反向叠）：
  art/fx_awaken_lava_base_n/d   基底：split-n1 5帧（0~3 播放后定格 4.png 保持到演出结束）+
        split-d 12帧（11 起爆帧在前 + 0~10 翻滚），18fps
  art/fx_awaken_lava_rocks      split-n2 8帧 宽扁碎石弹开（基底同位）
  art/fx_awaken_impact          impact-d 4帧 金色星芒（命中帧地面冲击）
  art/fx_awaken_pillar_d/n      kaaa-d2 3帧 黑底火柱(158x422 底锚) + kaaa-n 4帧 烟雾（真透明直接用
        = 正向叠，用户 18:27 拍板「冲天火光正向叠加烟雾」；播放序 3→0→1→2 按用户列举序），
        tick 每段一根；烟雾层级高于火柱（运行时 Z_SMOKE）
  art/fx_awaken_flyrock         飞天石头 6 种（2026-11-22 用户定义三层合成）：
        exi-particle i 石头外形(透明底正向) + particle-d i 反向叠特效(黑底 key_black 打底)
        + particle-n i 正向叠特效(透明底盖顶)，三层 bbox 中心对齐后离线 alpha 合成单贴图，
        tres 含 r0~r5 六个单帧动画，运行时随机取一种向上抛飞
  art/fx_awaken_burst           kaaa-d1 1帧 大爆闪
  art/fx_awaken_lightpillar     existence 0 1帧 白光柱（透明底）
  art/fx_awaken_rock_n/d        (已下线 2026-11-22：particle-n/d 实为飞天石头逐种配对特效，不再是 6 帧序列)
  art/fx_awaken_chips           (已下线 2026-11-22：exi-particle 实为 6 种石头外形，不再是碎石动画帧)
  art/fx_awaken_fire            fire-d 1帧 火星
  art/fx_awaken_smoke           smoke-d 1帧 烟
"""
from PIL import Image
import numpy as np
import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
from pathlib import Path

ART_LIBRARY = Path(os.environ.get("NAIWA_ART_SOURCE") or (Path(__file__).resolve().parents[2] / "素材"))
BLADE_SRC = str(ART_LIBRARY / "视频素材/奶蛙/jineng/觉醒/觉醒刀.png")
FLASH_DIR = str(ART_LIBRARY / "xs031光效/xs031-DNF-光效/effect301-370/effect319/sword-dodge.img")
MARK_DIR = str(ART_LIBRARY / "xs031光效/xs031-DNF-光效/effect301-370/effect319/target-dodge.img")
EFFECT_DIR = str(ART_LIBRARY / "xs031光效/xs031-DNF-光效/effect301-370/effect319")
OUT = os.path.join(ROOT, 'art')

CANVAS_WH = (128, 187)   # 统一画布（宽,高，PIL 惯例；取最大帧），帧内容按 bbox 中心对齐画布中心
CANVAS_HW = (187, 128)   # 同一画布的 numpy (高,宽) 表述，供 shape 断言用
SPEED = 10.0         # 估放初值，游戏内看节奏再调

MARK_WH = (80, 94)      # 敌人标记帧统一尺寸（target-dodge 0~3 原生一致）
MARK_HW = (94, 80)      # 同上的 numpy (高,宽) 表述
MARK_SPEED = 10.0       # 标记循环帧率，估放初值

AWAKEN_FPS = 18.0       # 拔刀段特效帧率：与本体 18fps 同步（F135x3 对应 change 3 帧、F138~140 对应 slash 3 帧）
CHANGE_WH = (256, 232)  # change 组统一画布（n+d 全 6 帧最大宽高），bbox 中心对齐
CHANGE_HW = (232, 256)
SLASH_WH = (266, 167)   # slash 组统一画布（n+d 全 7 帧最大宽高）
SLASH_HW = (167, 266)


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
    """把帧内容按非透明像素 bbox 中心平移到画布中心（7/8 是裁剪帧，画布居中会错位）。
    canvas_wh = (宽, 高)。"""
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


def write_sheet(png_name, rgba_frames):
    n, h, w = len(rgba_frames), rgba_frames[0].shape[0], rgba_frames[0].shape[1]
    strip = np.concatenate(rgba_frames, axis=1)
    Image.fromarray(strip, 'RGBA').save(os.path.join(OUT, png_name))
    return (w * n, h)


def write_tres(tres_name, png_name, n, w, h, loop, speed):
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
              '"name": &"default",', '"speed": %s' % speed, '}]', '']
    open(os.path.join(OUT, tres_name), 'w', encoding='utf-8').write('\n'.join(lines))


checks = []


def chk(label, ok):
    checks.append(ok)
    print(('PASS' if ok else 'FAIL'), label)


def main():
    # 1. 刀本体：透明底单图直接拷贝
    blade_im = Image.open(BLADE_SRC).convert('RGBA')
    chk('刀源透明底(四角alpha=0)', all(blade_im.getpixel(p)[3] == 0 for p in [(0, 0), (0, blade_im.height - 1), (blade_im.width - 1, 0), (blade_im.width - 1, blade_im.height - 1)]))
    shutil.copyfile(BLADE_SRC, os.path.join(OUT, 'fx_awaken_blade.png'))
    print('刀本体 %dx%d -> art/fx_awaken_blade.png' % blade_im.size)

    # 2. 闪光序列 4~8：key_black + bbox 中心对齐
    rgba_frames = []
    for i in range(4, 9):
        im = Image.open(os.path.join(FLASH_DIR, '%d.png' % i)).convert('RGBA')
        raw = np.asarray(im)
        rgba_frames.append(align_center(key_black(raw), CANVAS_WH))
    a0 = rgba_frames[0][:, :, 3]
    chk('5帧序列尺寸统一%dx%d' % CANVAS_WH, all(f.shape[:2] == CANVAS_HW for f in rgba_frames))
    chk('闪光帧角透明(key_black生效)', all(f[0, 0, 3] == 0 for f in rgba_frames))
    chk('末帧留红轮廓(可见像素>50)', int((rgba_frames[-1][:, :, 3] > 60).sum()) > 50)

    sz = write_sheet('fx_awaken_flash.png', rgba_frames)
    write_tres('fx_awaken_flash_frames.tres', 'fx_awaken_flash.png', 5, CANVAS_WH[0], CANVAS_WH[1], False, SPEED)
    chk('闪光图集 %s' % (sz,), sz == (CANVAS_WH[0] * 5, CANVAS_WH[1]))

    # 3. 敌人标记序列 0~3：key_black（尺寸统一 80x94，先 key_black 再 bbox 对齐防意外裁剪帧）
    mark_frames = []
    for i in range(4):
        im = Image.open(os.path.join(MARK_DIR, '%d.png' % i)).convert('RGBA')
        raw = np.asarray(im)
        mark_frames.append(align_center(key_black(raw), MARK_WH))
    chk('标记4帧尺寸统一%dx%d' % MARK_WH, all(f.shape[:2] == MARK_HW for f in mark_frames))
    chk('标记帧角透明(key_black生效)', all(f[0, 0, 3] == 0 for f in mark_frames))

    msz = write_sheet('fx_awaken_mark.png', mark_frames)
    write_tres('fx_awaken_mark_frames.tres', 'fx_awaken_mark.png', 4, MARK_WH[0], MARK_WH[1], True, MARK_SPEED)
    chk('标记图集 %s' % (msz,), msz == (MARK_WH[0] * 4, MARK_WH[1]))

    # 4. 拔刀段复合特效：n 组源已是透明底直接用（取证 corner alpha=0），d 组黑底 key_black
    def load_group(group, n, canvas_wh):
        frames = []
        for i in range(n):
            im = Image.open(os.path.join(EFFECT_DIR, group, '%d.png' % i)).convert('RGBA')
            raw = np.asarray(im)
            frames.append(align_center(key_black(raw), canvas_wh))
        return frames

    change_n = load_group('change-n.img', 3, CHANGE_WH)   # 透明底，key_black 对全透明像素是恒等变换
    change_d = load_group('change-d.img', 3, CHANGE_WH)
    slash_n = load_group('slash-n.img', 3, SLASH_WH)
    slash_d = load_group('slash-d.img', 4, SLASH_WH)
    chk('change组6帧统一%dx%d' % CHANGE_WH, all(f.shape[:2] == CHANGE_HW for f in change_n + change_d))
    chk('slash组7帧统一%dx%d' % SLASH_WH, all(f.shape[:2] == SLASH_HW for f in slash_n + slash_d))
    chk('n/d层角透明(叠加就绪)', all(f[0, 0, 3] == 0 for f in change_n + change_d + slash_n + slash_d))

    for name, frames, wh, fps in [
        ('fx_awaken_change_n', change_n, CHANGE_WH, AWAKEN_FPS),
        ('fx_awaken_change_d', change_d, CHANGE_WH, AWAKEN_FPS),
        ('fx_awaken_slash_n', slash_n, SLASH_WH, AWAKEN_FPS),
        ('fx_awaken_slash_d', slash_d, SLASH_WH, AWAKEN_FPS),
    ]:
        sz = write_sheet('%s.png' % name, frames)
        write_tres('%s_frames.tres' % name, '%s.png' % name, len(frames), wh[0], wh[1], False, fps)
        chk('%s图集 %s' % (name, sz), sz == (wh[0] * len(frames), wh[1]))

    # 5. 熔岩冲天迸发段：通用组处理器（黑底目录 key_black 反向叠，透明/白底目录直接用）
    def load_dir(group, canvas_wh, direct=False):
        """direct=True：真透明素材直接用原始 RGBA（保留素材自带半透明渐变）；
        默认 key_black 反解黑底。"""
        d = os.path.join(EFFECT_DIR, group)
        files = sorted(f for f in os.listdir(d) if f.endswith('.png'))
        frames = []
        for f in files:
            im = Image.open(os.path.join(d, f)).convert('RGBA')
            raw = np.asarray(im)
            if not direct:
                raw = key_black(raw)
            frames.append(align_center(raw, canvas_wh))
        return frames

    def build_group(png_name, group, order, canvas_wh, fps, loop=False, direct=False):
        """order: 播放帧号列表；canvas_wh=(宽,高)。direct=True 走真透明直用。"""
        all_frames = load_dir(group, canvas_wh, direct)
        frames = [all_frames[i] for i in order]
        sz = write_sheet('%s.png' % png_name, frames)
        write_tres('%s_frames.tres' % png_name, '%s.png' % png_name, len(frames), canvas_wh[0], canvas_wh[1], loop, fps)
        chk('%s %d帧 %s' % (png_name, len(frames), sz), sz == (canvas_wh[0] * len(frames), canvas_wh[1]))
        chk('%s角透明' % png_name, all(f[0, 0, 3] == 0 for f in frames))

    def build_mirror_group(png_name, group, order, canvas_wh, fps, loop=False):
        """半边素材专用：每帧 = 原图 + 水平镜像 拼成完整柱（拼缝=柱轴，内容贴右缘被裁）。
        canvas_wh 传拼接后单帧画布（宽=原素材宽*2 上取整对齐）。"""
        d = os.path.join(EFFECT_DIR, group)
        files = sorted(f for f in os.listdir(d) if f.endswith('.png'))
        composed = []
        for f in files:
            im = Image.open(os.path.join(d, f)).convert('RGBA')
            raw = key_black(np.asarray(im))
            full = np.concatenate([raw, np.fliplr(raw)], axis=1)  # 拼缝连续：raw 最右列接镜像最左列
            composed.append(align_center(full, canvas_wh))
        frames = [composed[i] for i in order]
        sz = write_sheet('%s.png' % png_name, frames)
        write_tres('%s_frames.tres' % png_name, '%s.png' % png_name, len(frames), canvas_wh[0], canvas_wh[1], loop, fps)
        chk('%s %d帧 %s' % (png_name, len(frames), sz), sz == (canvas_wh[0] * len(frames), canvas_wh[1]))
        chk('%s角透明' % png_name, all(f[0, 0, 3] == 0 for f in frames))
        # 对称自检：左右两半非透明总量相对差 < 5%（bbox 居中的半像素偏移会造成少量误差）
        for f in frames:
            alpha = f[:, :, 3]
            w = alpha.shape[1]
            left_sum: int = int(alpha[:, :w // 2].sum())
            right_sum: int = int(alpha[:, w // 2:].sum())
            chk('%s左右对称(相对差%.1f%%)' % (png_name, 100.0 * abs(left_sum - right_sum) / max(left_sum, right_sum, 1)),
                abs(left_sum - right_sum) < 0.05 * max(left_sum, right_sum, 1))

    LAVA_BASE_WH = (524, 177)     # split-n1/split-d 联合最大
    ROCKS_WH = (391, 153)         # split-n2
    IMPACT_WH = (342, 119)        # impact-d
    PILLAR_WH = (316, 422)        # kaaa-d2 火柱（半边素材 158 宽镜像拼接成 316，高 422，底锚在地面）
    PILLARN_WH = (142, 188)       # kaaa-n 烟柱
    BURST_WH = (357, 245)         # kaaa-d1
    LIGHTP_WH = (114, 297)        # existence 0
    ROCK_WH = (62, 100)           # 飞天石头合成画布（exi-particle/particle-n/d 三组联合最大）
    FIRE_WH = (238, 120)          # fire-d
    SMOKE_WH = (278, 141)         # smoke-d

    # 基底 split-n1：真透明素材直接用（用户 18:09 拍板「真透明不需要叠加」——key_black 会毁掉
    # 素材自带半透明渐变，是游戏内基底发黑发暗的根因）；帧序 4→0→1→2→3（4.png 列首=烧焦圈先现，
    # 岩石隆起 0~3 变暗收尾），hold 末帧到整个动画结束。
    build_group('fx_awaken_lava_base_n', 'split-n1.img', [4, 0, 1, 2, 3], LAVA_BASE_WH, AWAKEN_FPS, direct=True)
    build_group('fx_awaken_lava_base_d', 'split-d.img', [11, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10], LAVA_BASE_WH, AWAKEN_FPS)
    build_group('fx_awaken_lava_rocks', 'split-n2.img', range(8), ROCKS_WH, AWAKEN_FPS)
    build_group('fx_awaken_impact', 'impact-d.img', range(4), IMPACT_WH, AWAKEN_FPS)
    build_mirror_group('fx_awaken_pillar_d', 'kaaa-d2.img', range(3), PILLAR_WH, AWAKEN_FPS)
    # 烟雾（kaaa-n）：真透明素材直接用=正向叠（此前 key_black 会毁掉烟雾 alpha 渐变，与基底同坑）；
    # 播放序 3→0→1→2 按用户 18:27 列举序（先疏后密的升腾节奏，游戏内看效果可调回 0→3）
    build_group('fx_awaken_pillar_n', 'kaaa-n.img', [3, 0, 1, 2], PILLARN_WH, AWAKEN_FPS, direct=True)
    build_group('fx_awaken_burst', 'kaaa-d1.img', range(1), BURST_WH, AWAKEN_FPS)
    build_group('fx_awaken_lightpillar', 'existence.img', [0], LIGHTP_WH, AWAKEN_FPS)
    # 飞天石头（2026-11-22 用户定义三层合成）：每种石头 i = particle-d i（黑底 key_black 反向叠，
    # 打底）→ exi-particle i（石头外形，透明底正向）→ particle-n i（透明底正向特效，盖顶）。
    # 三层各自 bbox 中心对齐同一画布后离线 alpha 合成——运行时单贴图单帧，省 3 层节点对位。
    def build_flyrock(png_name, canvas_wh, fps):
        cw, ch = canvas_wh

        def load_one(group, direct):
            im = Image.open(os.path.join(EFFECT_DIR, group, '%d.png' % i)).convert('RGBA')
            raw = np.asarray(im)
            if not direct:
                raw = key_black(raw)
            return Image.fromarray(align_center(raw, canvas_wh), 'RGBA')

        composed = []
        for i in range(6):
            d_im = load_one('particle-d.img', False)      # 反向叠特效层（黑底→key_black）
            body_im = load_one('exi-particle.img', True)  # 石头外形（真透明正向）
            n_im = load_one('particle-n.img', True)       # 正向叠特效层（真透明盖顶）
            merged = Image.alpha_composite(Image.alpha_composite(d_im, body_im), n_im)
            composed.append(np.asarray(merged))
        chk('飞天石头6帧统一%dx%d' % canvas_wh, all(f.shape[:2] == (canvas_wh[1], canvas_wh[0]) for f in composed))
        chk('飞天石头角透明(合成未越界)', all(f[0, 0, 3] == 0 for f in composed))
        sz = write_sheet('%s.png' % png_name, composed)
        # tres：6 个单帧动画 r0~r5（运行时随机取一种；静止显示，飞天感由位移 tween 驱动）
        lines = ['[gd_resource type="SpriteFrames" format=3]', '',
                 '[ext_resource type="Texture2D" path="res://art/%s.png" id="1"]' % png_name, '']
        for j in range(6):
            lines += ['[sub_resource type="AtlasTexture" id="F%d"]' % j,
                      'atlas = ExtResource("1")',
                      'region = Rect2(%d, 0, %d, %d)' % (j * cw, cw, ch),
                      'filter_clip = true', '']
        anims = []
        for j in range(6):
            anims.append('{\n"frames": [{"duration": 1.0, "texture": SubResource("F%d")}],\n'
                         '"loop": 0,\n"name": &"r%d",\n"speed": %s\n}' % (j, j, fps))
        lines += ['[resource]', 'animations = [%s]' % ', '.join(anims), '']
        open(os.path.join(OUT, '%s_frames.tres' % png_name), 'w', encoding='utf-8').write('\n'.join(lines))
        chk('飞天石头图集 %s' % (sz,), sz == (cw * 6, ch))

    build_flyrock('fx_awaken_flyrock', ROCK_WH, AWAKEN_FPS)
    build_group('fx_awaken_fire', 'fire-d.img', range(1), FIRE_WH, AWAKEN_FPS)
    build_group('fx_awaken_smoke', 'smoke-d.img', range(1), SMOKE_WH, AWAKEN_FPS)

    print('合计 %d/%d PASS' % (sum(checks), len(checks)))
    raise SystemExit(0 if all(checks) else 1)


if __name__ == '__main__':
    main()
