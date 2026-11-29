# -*- coding: utf-8 -*-
"""改 project.godot 输入映射：
1) 覆盖 F/E/R 三个旧技能键 -> 新技能（soul_hand / soul_seal / earth_crush）
   旧技能 thrust(F) / charge(E) / dual(R) 的按键被占用：把这三个 action 的 events 清空，
   动画与代码逻辑保留（dual 仍可由 Q强化+X 触发），避免同键双触发。
2) 新增 W/A/S/D/G 五个键 -> frenzy / eruption / slam / cross / blood_sword。
WASD 之前已从移动解绑，当前空闲。
"""
import os
import re

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(BASE, "project.godot")

# 物理键码：W87 A65 S83 D68 G71 F70 E69 R82
KEY_EVENT = ('Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"",'
             '"device":0,"window_id":0,"alt_pressed":false,"shift_pressed":false,'
             '"ctrl_pressed":false,"meta_pressed":false,"pressed":false,"keycode":0,'
             '"physical_keycode":%d,"key_label":0,"unicode":0,"location":0,"echo":false,'
             '"script":null)')

# 新动作 -> 物理键码（不含被覆盖的 F/E/R，那三个复用已有 action 名）
NEW_ACTIONS = [
    ("frenzy", 87),       # W 暴走
    ("eruption", 65),     # A 怒气爆发
    ("slam", 83),         # S 崩山击
    ("cross", 68),        # D 十字斩
    ("blood_sword", 71),  # G 血剑
]

# F/E/R 覆盖：新建 action 名（与动画名一致），并清空被占键的旧 action events
OVERRIDE = [
    ("soul_grasp", 69),   # E 噬魂封魔斩
    ("soul_hand", 70),    # F 噬魂之手
    ("earth_crush", 82),  # R 崩山裂地斩
]

CLEAR_ACTIONS = ["charge", "thrust", "dual"]  # 被占键的旧动作，清空 events 保留定义


def action_block(name: str, keycode: int) -> str:
    return ('%s={\n"deadzone": 0.2,\n"events": Array[InputEvent]([%s])\n}\n'
            % (name, KEY_EVENT % keycode))


def empty_action(name: str) -> str:
    return '%s={\n"deadzone": 0.2,\n"events": Array[InputEvent]([])\n}\n' % name


def main() -> None:
    with open(GODOT, encoding="utf-8") as fh:
        text = fh.read()

    # 幂等：若所有新动作已存在则跳过
    if all(('%s={' % name) in text for name, _ in (NEW_ACTIONS + OVERRIDE)):
        print("新动作已全部存在，跳过新增。")

    # 1) 清空被占键的旧动作 events（整块替换）
    for name in CLEAR_ACTIONS:
        pat = re.compile(r'(?m)^%s=\{\n.*?\n\}\n' % re.escape(name), re.S)
        new_text, n = pat.subn(empty_action(name), text, count=1)
        if n != 1:
            raise SystemExit("清空动作失败: %s (匹配 %d)" % (name, n))
        text = new_text
        print("已清空旧动作按键:", name)

    # 2) 在 counter={ 前插入新动作（保持 [input] 段内）
    anchor = "counter={"
    if anchor not in text:
        raise SystemExit("定位锚点失败: 找不到 counter={")
    additions = "".join(action_block(n, k) for n, k in (NEW_ACTIONS + OVERRIDE))
    text = text.replace(anchor, additions + anchor, 1)
    print("已新增动作:", ", ".join(n for n, _ in (NEW_ACTIONS + OVERRIDE)))

    with open(GODOT, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)


if __name__ == "__main__":
    main()
