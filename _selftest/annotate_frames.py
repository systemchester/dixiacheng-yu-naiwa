# -*- coding: utf-8 -*-
"""在 fighter.png 上标注每个 AtlasTexture 的帧编号 F0..F177。
同时按动画行切出 4 张分块放大图，方便逐帧读取编号。
只生成图片，不改动 fighter.png / fighter_frames.tres。
"""
import os
import re

from PIL import Image, ImageDraw, ImageFont

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TRES = os.path.join(BASE, "art", "fighter_frames.tres")
SRC = os.path.join(BASE, "art", "fighter.png")
OUT = os.path.join(BASE, "art", "fighter_numbered.png")


def load_frames():
    s = open(TRES, encoding="utf-8").read()
    blocks = [b for b in re.split(r"\n(?=\[sub_resource )", s)
              if 'type="AtlasTexture"' in b]
    frames = []
    for b in blocks:
        m_id = re.search(r'id="F(\d+)"', b)
        m_reg = re.search(r"region = Rect2\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*,\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)", b)
        if not (m_id and m_reg):
            continue
        fid = int(m_id.group(1))
        x, y, w, h = (int(float(v)) for v in m_reg.groups())
        frames.append((fid, x, y, w, h))
    frames.sort()
    return frames


def pick_font(size):
    for path in (os.path.join(os.getenv("WINDIR", ""), "Fonts", "arialbd.ttf"),
                 os.path.join(os.getenv("WINDIR", ""), "Fonts", "segoeuib.ttf"),
                 os.path.join(os.getenv("WINDIR", ""), "Fonts", "dejavu-sans-bold.ttf")):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def annotate(img, frames, font, crop_box=None):
    """crop_box=None 表示整图；否则只画落在该区域的帧（坐标平移）。"""
    ox = crop_box[0] if crop_box else 0
    oy = crop_box[1] if crop_box else 0
    target = img.crop(crop_box) if crop_box else img.copy()
    draw = ImageDraw.Draw(target)
    for fid, x, y, w, h in frames:
        lx, ly = x - ox + 2, y - oy + 2
        # 跳过完全不在裁剪区内的帧
        if crop_box and (lx > target.width or ly > target.height or
                         lx + 90 < 0 or ly + 30 < 0):
            continue
        label = "F%d" % fid
        tw = int(draw.textlength(label, font=font))
        pad_x, bh = 6, 30
        # 半透明蓝底 + 白描边 + 白字，压在帧左上角内部
        draw.rounded_rectangle(
            (lx, ly, lx + tw + pad_x * 2, ly + bh),
            radius=6, fill=(13, 71, 161, 232),
            outline=(255, 255, 255, 255), width=2)
        draw.text((lx + pad_x, ly + 3), label, font=font,
                  fill=(255, 255, 255, 255), anchor="lt")
        # 极淡的框标出该帧 region 边界，便于认清裁切范围
        draw.rectangle((x - ox, y - oy, x - ox + w, y - oy + h),
                       outline=(220, 40, 40, 60), width=1)
    return target


def main():
    frames = load_frames()
    img = Image.open(SRC).convert("RGBA")
    print("image:", img.size, " frames:", len(frames))

    font = pick_font(24)
    full = annotate(img, frames, font)
    full.convert("RGB").save(OUT, quality=95)
    print("saved:", OUT, full.size)

    # 按行(y)分组，每 4 行一块，避免把某一帧切断
    ys = sorted(set(y for _, _, y, _, _ in frames))
    print("rows:", len(ys), "y:", ys)
    for i in range(0, len(ys), 4):
        group = ys[i:i + 4]
        y0 = max(0, group[0] - 6)
        # 用本块内所有帧的实际底边决定下边界，避免高帧被切断
        bottom = max(y + h for _, _, y, _, h in frames if y in group)
        y1 = min(img.height, bottom + 6)
        box = (0, y0, img.width, y1)
        part = annotate(img, frames, pick_font(30), box)
        path = os.path.join(BASE, "art", "fighter_numbered_p%d.png" % (i // 4 + 1))
        part.convert("RGB").save(path, quality=95)
        print("saved:", path, part.size, "y", y0, "-", y1)


if __name__ == "__main__":
    main()
