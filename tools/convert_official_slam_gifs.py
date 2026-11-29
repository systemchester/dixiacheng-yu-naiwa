# 官方崩山击落地 gif → 翼/角两张横排序列帧 PNG（抠白转透明 alpha，游戏内正常叠加）
# 组装方式（用户 2026-11-21 口述拍板）：
#   翼组 = 图1(白芯描边层) + 图2(实心层)，两层"坐标相同"叠合 → 完整翼形，作上半边
#   角组 = 图3(白芯描边层) + 图4(实心层)，两层"坐标相同"叠合 → 完整角形，作下半边
#   翼组在上、角组在下，同锚点上下拼成一个完整形状（游戏内再校准组间距）
# 层间偏移依据：alpha 互相关搜索，峰值帧(第3帧)最优 —— 翼 (14,11)、角 (4,11)，
#   全 6 帧固定用峰值帧偏移（早期帧形状小、相关性弱，偏移噪声大，不逐帧跟随）。
# 叠放次序：实心层压在描边层上面（内芯保持纯红、白芯高光从实心轮廓外露出），
#   与 外部工具/bengshan_gif_frames/best_a_f2.png 取证预览一致。
# 抠白原理同 convert_official_cross_gifs.py：
#   alpha = 255 - min(r,g,b)，特效色 = (c - (255-alpha)) * 255 / alpha
# 用法: python convert_official_slam_gifs.py
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageSequence

SRC = Path(__file__).resolve().parents[1] / "art" / "fx_official_gif_src"
JOBS = [
    # (输出名, 描边层gif, 实心层gif, 实心层偏移(dx,dy), 描边层尺寸(w,h), 实心层尺寸(w,h))
    ("fx_slam_wing", "91815cd756da1f79b5279a49098fa91a_0.gif",
     "702681f964c2b70c0c354e8b39a1e239_0.gif", (14, 11), (322, 134), (306, 118)),
    ("fx_slam_horn", "4f03a5e88abb6c5fee8f44e2419ea23d_0.gif",
     "031dcf38c8e3a51807daf0e1673e75a3_0.gif", (4, 11), (204, 111), (188, 96)),
]
ART = Path(__file__).resolve().parents[1] / "art"
BAK = ART / "fx_official_gif_src"

_pass = 0
_fail = 0

def check(label, ok):
    global _pass, _fail
    _pass += 1 if ok else 0
    _fail += 0 if ok else 1
    print(f"[SLAMCONV] {label}: {'PASS' if ok else 'FAIL'}")

def key_white(rgb: np.ndarray) -> np.ndarray:
    """白底反解为 RGBA（uint8 HxWx4）。近白（min>=250）视为底色直接置全透明。
    注意通道运算必须用 int32：int16 下 c*255（c>128 时 >32767）会溢出回绕，
    亮色通道会被错误清零（表现为红色变墨绿），2026-11-21 定位后改定。"""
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

def decode_gif(path: Path) -> list:
    im = Image.open(path)
    return [np.asarray(f.convert("RGB")) for f in ImageSequence.Iterator(im)]

BAK.mkdir(exist_ok=True)
for out_name, outline_gif, solid_gif, (sdx, sdy), size_o, size_s in JOBS:
    frames_o = decode_gif(SRC / outline_gif)
    frames_s = decode_gif(SRC / solid_gif)
    check(f"{out_name} 描边层帧数={len(frames_o)}", len(frames_o) == 6)
    check(f"{out_name} 实心层帧数={len(frames_s)}", len(frames_s) == 6)
    W_o, H_o = size_o
    W_s, H_s = size_s
    same_o = all(f.shape[:2] == (H_o, W_o) for f in frames_o)
    same_s = all(f.shape[:2] == (H_s, W_s) for f in frames_s)
    check(f"{out_name} 描边层全帧 {size_o[0]}x{size_o[1]}", same_o)
    check(f"{out_name} 实心层全帧 {size_s[0]}x{size_s[1]}", same_s)
    # 实心层按偏移放进描边层画布，不能出界（出界=裁切丢失）
    fits = (0 <= sdx and 0 <= sdy
            and sdx + W_s <= W_o and sdy + H_s <= H_o)
    check(f"{out_name} 实心层偏移({sdx},{sdy})不出界", fits)

    rgba_frames = []
    for fo, fs in zip(frames_o, frames_s):
        canvas = np.zeros((H_o, W_o, 4), dtype=np.uint8)
        canvas[:, :, :] = key_white(fo)                      # 描边层打底
        solid = key_white(fs)
        h, w = solid.shape[:2]
        region = canvas[sdy:sdy + h, sdx:sdx + w]
        sa = solid[:, :, 3:4].astype(np.float32) / 255.0     # 实心层压在描边层上（normal 混合）
        region[:, :, :3] = np.clip(solid[:, :, :3] * sa + region[:, :, :3] * (1.0 - sa), 0, 255).astype(np.uint8)
        region[:, :, 3:] = np.clip(sa * 255.0 + region[:, :, 3:] * (1.0 - sa), 0, 255).astype(np.uint8)
        rgba_frames.append(canvas)
    strip = np.concatenate(rgba_frames, axis=1)
    out = ART / f"{out_name}.png"
    Image.fromarray(strip, "RGBA").save(out)
    check(f"{out_name}.png 拼图尺寸 {strip.shape[1]}x{strip.shape[0]}",
          (strip.shape[1], strip.shape[0]) == (size_o[0] * 6, size_o[1]))
    corners = [strip[0, 0, 3], strip[0, -1, 3], strip[-1, 0, 3], strip[-1, -1, 3]]
    check(f"{out_name} 四角透明 {list(corners)}", max(corners) == 0)
    vis = strip[strip[:, :, 3] > 100]
    reds = int(((vis[:, 0] > 120) & (vis[:, 0] > vis[:, 1] + 40) & (vis[:, 0] > vis[:, 2] + 40)).sum())
    check(f"{out_name} 可见红色像素({reds})", reds > 1000)
    # 描边发光圈：实心层轮廓之外（alpha<=10）仍要有描边层的可见像素（alpha>60），
    # 说明两层"坐标相同"叠合后，发光圈包在实心身外——这是组内叠合成功的标志。
    solid_a_full = np.zeros((H_o, W_o), dtype=np.uint8)   # 实心层放进描边层画布坐标系
    solid_a_full[sdy:sdy + H_s, sdx:sdx + W_s] = key_white(frames_s[2])[:, :, 3]
    outline_a = key_white(frames_o[2])[:, :, 3]
    ring_a = outline_a.copy()
    ring_a[solid_a_full > 10] = 0       # 挖掉实心轮廓，只留外圈
    ring_px = int((ring_a > 60).sum())
    check(f"{out_name} 描边发光圈像素({ring_px})", ring_px > 200)
    (BAK / outline_gif).write_bytes((SRC / outline_gif).read_bytes())
    (BAK / solid_gif).write_bytes((SRC / solid_gif).read_bytes())
    print(f"[SLAMCONV] 源gif留档 -> {BAK / outline_gif} / {BAK / solid_gif}")
print(f"[SLAMCONV] TOTAL {_pass}/{_pass + _fail}")
sys.exit(0 if _fail == 0 else 1)
