# 官方十字斩 gif → 横排序列帧 PNG
# 定案（2026-11-21 用户对照崩山击拍板）：抠白转透明 alpha + 游戏内正常叠加，
#   与 convert_official_slam_gifs.py（崩山击，游戏内鲜红成功案例）同一条路线。
#   ⚠ 抠图反解必须用 int32/int64：int16 下 (255-0)*255=65025 会回绕成负数，
#     把亮红 (255,0,31) 算成 (0,0,31)——发暗的真凶；崩山击脚本注释同样记录此坑。
# 用法: python convert_official_cross_gifs.py
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageSequence

USE_KEYING = True

SRC = Path(__file__).resolve().parents[1] / "art" / "fx_official_gif_src"
JOBS = [
    ("79e754999a3258806574fd6749a0a053_0.gif", "fx_cross_slash", (128, 179)),
    ("dd939d107250419a7de2d24e93d9d6a6_0.gif", "fx_cross_finish_cross", (113, 153)),
    ("9da442b6411ba81346138915c57e09ac_0.gif", "fx_cross_finish_arc", (148, 207)),
]
ART = Path(__file__).resolve().parents[1] / "art"
BAK = ART / "fx_official_gif_src"

_pass = 0
_fail = 0

def check(label, ok):
    global _pass, _fail
    _pass += 1 if ok else 0
    _fail += 0 if ok else 1
    print(f"[GIFCONV] {label}: {'PASS' if ok else 'FAIL'}")

def key_white(rgb: np.ndarray) -> np.ndarray:
    """白底反解为 RGBA（uint8 HxWx4）。近白（min>=250）视为底色直接置全透明。
    alpha 强化：>=160（核心）拉满 255，<160 按 160 归一化保留边缘渐变。"""
    px = rgb.astype(np.int32)  # 必须 int32：int16 下 255*255 溢出回绕（见文件头注释）
    mn = px.min(axis=2)
    alpha = np.where(mn >= 250, 0, 255 - mn)
    alpha = np.where(alpha >= 160, 255, alpha * 255 // 160)
    result = np.zeros((*px.shape[:2], 4), dtype=np.uint8)
    mask = alpha > 0
    a = alpha[mask].astype(np.int32)
    for ch in range(3):
        true_c = (px[:, :, ch][mask] - (255 - a)) * 255 // a
        result[:, :, ch][mask] = np.clip(true_c, 0, 255).astype(np.uint8)
    result[:, :, 3][mask] = alpha[mask].astype(np.uint8)
    return result

BAK.mkdir(exist_ok=True)
for src_name, out_name, expect_size in JOBS:
    src = SRC / src_name
    im = Image.open(src)
    frames = [np.asarray(f.convert("RGB")) for f in ImageSequence.Iterator(im)]
    check(f"{out_name} 解码帧数={len(frames)}", len(frames) > 0)
    same = all(f.shape == frames[0].shape for f in frames)
    check(f"{out_name} 全帧同尺寸 {frames[0].shape[1]}x{frames[0].shape[0]}", same and (frames[0].shape[1], frames[0].shape[0]) == expect_size)
    strip = np.concatenate(frames, axis=1)
    out = ART / f"{out_name}.png"
    if USE_KEYING:
        rgba = key_white(strip)
        Image.fromarray(rgba, "RGBA").save(out)
        corners = [int(rgba[0, 0, 3]), int(rgba[0, -1, 3]), int(rgba[-1, 0, 3]), int(rgba[-1, -1, 3])]
        check(f"{out_name} 四角透明 {corners}", max(corners) == 0)
        vis = rgba[rgba[:, :, 3] > 100]
        reds = int(((vis[:, 0] > 120) & (vis[:, 0] > vis[:, 1] + 40) & (vis[:, 0] > vis[:, 2] + 40)).sum())
        check(f"{out_name} 可见红色像素({reds})", reds > 100)
        # 亮红核心检查：仅当源 gif 里确实存在 (255,0,31) 时才要求保留（弧月无此色，自适应跳过）
        src_bright = int(((strip[:, :, 0] == 255) & (strip[:, :, 1] == 0) & (strip[:, :, 2] == 31)).sum())
        if src_bright > 100:
            bright = int(((rgba[:, :, 0] == 255) & (rgba[:, :, 1] == 0) & (rgba[:, :, 2] == 31)).sum())
            check(f"{out_name} 亮红核心保留({bright}/{src_bright})", bright == src_bright)
        else:
            print(f"[GIFCONV] {out_name} 源gif无(255,0,31)亮红({src_bright})，跳过核心检查")
    else:
        Image.fromarray(strip, "RGB").save(out)
        corner = (int(strip[0, 0, 0]), int(strip[0, 0, 1]), int(strip[0, 0, 2]))
        check(f"{out_name} 白底保留 {corner}", min(corner) > 240)
        colors = strip.reshape(-1, 3)
        reds = int(((colors[:, 0] > 120) & (colors[:, 0] > colors[:, 1] + 40) & (colors[:, 0] > colors[:, 2] + 40)).sum())
        check(f"{out_name} 红色像素存在({reds})", reds > 100)
    print(f"{out_name}.png 尺寸 {strip.shape[1]}x{strip.shape[0]} 模式={'抠图透明' if USE_KEYING else '白底(正片叠底)'}")
    (BAK / src_name).write_bytes(src.read_bytes())
    print(f"[GIFCONV] 源gif留档 -> {BAK / src_name}")
print(f"[GIFCONV] TOTAL {_pass}/{_pass + _fail}")
sys.exit(0 if _fail == 0 else 1)
