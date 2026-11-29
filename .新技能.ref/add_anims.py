# -*- coding: utf-8 -*-
"""向 fighter_frames.tres 追加 8 个新技能动画段（18fps / 单次）。
只复用已有 AtlasTexture (F0..F177)，不新增子资源、不改 load_steps。
幂等：已存在的动画名会跳过，可安全重跑。
"""
import os

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TRES = os.path.join(BASE, "art", "fighter_frames.tres")

# (动画名, 帧号列表)  —— 帧号来自用户填的「技能帧号表.xlsx」，全部 18fps 单次
NEW_ANIMS = [
    ("frenzy",      [156, 157, 158, 159, 160, 161, 162, 163, 164, 165, 166, 167]),  # 暴走
    ("eruption",    [156, 157, 158, 159, 160, 161, 162, 163, 164, 165, 166, 167]),  # 怒气爆发
    ("cross",       [42, 43, 44, 45, 46, 47, 61, 62, 63, 64, 135, 136, 137, 138, 139, 140]),  # 十字斩
    ("slam",        [94, 95, 96, 97, 69]),                                            # 崩山击
    ("soul_hand",   [170, 171, 172, 172, 172, 172]),                                  # 噬魂之手
    ("soul_grasp",  [170, 171, 172, 172, 172, 172, 82, 83, 84, 85, 86, 87]),          # 噬魂封魔斩
    ("earth_crush", [151, 151, 151, 94, 95, 96, 97, 69]),                             # 崩山裂地斩
    ("blood_sword", [51, 52, 53, 126, 127, 128]),                                     # 血剑
]


def anim_line(name: str, frames: list) -> str:
    cells = ", ".join('{"duration": 1.0, "texture": SubResource("F%d")}' % f for f in frames)
    return '{"name": &"%s", "speed": 18.0, "loop": false, "frames": [%s]}' % (name, cells)


def main() -> None:
    with open(TRES, encoding="utf-8") as fh:
        text = fh.read()

    # 动画数组结尾是 cut_4 段的 "}]}]"，最后一个 ]} 是 animations 数组 + resource
    marker = 'SubResource("F69")}]}]'
    if text.count(marker) != 1:
        raise SystemExit("定位锚点失败：期望唯一 marker，实际 %d 处" % text.count(marker))

    added = []
    chunks = []
    for name, frames in NEW_ANIMS:
        if '"name": &"%s"' % name in text:
            print("跳过已存在:", name)
            continue
        chunks.append(anim_line(name, frames))
        added.append(name)

    if not chunks:
        print("无需新增，所有动画段已存在。")
        return

    insert = 'SubResource("F69")}]},\n' + ",\n".join(chunks) + ']}'
    text = text.replace(marker, insert)

    with open(TRES, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)

    print("已追加 %d 段:" % len(added), ", ".join(added))
    print("load_steps 未变（无新子资源）")


if __name__ == "__main__":
    main()
