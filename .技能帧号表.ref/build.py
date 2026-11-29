# -*- coding: utf-8 -*-
"""生成「技能帧号表」：技能 / 帧号 / 备注 三列。
现有 23 个动画段作参考行（帧号取自 fighter_frames.tres 的真实序列），
末尾预留 5 行空白供填写新技能。
"""
import os
import re

try:
    import openpyxl
except ImportError:
    import subprocess, sys
    subprocess.check_call([sys.executable, "-m", "pip", "install", "--quiet", "openpyxl>=3.1.0"])
    import openpyxl

from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.datavalidation import DataValidation


def xl_color(css_hex: str) -> str:
    value = css_hex.removeprefix("#").upper()
    if len(value) != 6:
        raise ValueError(f"Expected #RRGGBB, got: {css_hex}")
    return "FF" + value


XL_HEAD_BG = xl_color("#4472C4")
XL_HEAD_FG = xl_color("#FFFFFF")
XL_INPUT_BG = xl_color("#D9E2F3")
XL_BORDER = xl_color("#BFBFBF")
XL_TEXT = xl_color("#1A1A1A")
XL_MUTED = xl_color("#808080")

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TRES = os.path.join(BASE, "art", "fighter_frames.tres")
OUTPUT = os.path.join(BASE, "技能帧号表.xlsx")
TITLE = "技能帧号表"

# 现有动画段的中文说明 / 特殊标注
NOTE = {
    "idle": "待机循环",
    "idle_original": "原始待机循环（备用）",
    "run": "奔跑循环",
    "quick_pair": "疾跑二连斩",
    "saber": "完整刀术（普攻全套源帧）",
    "dual": "双刀四连（buff 强化状态下的普攻）",
    "jump": "起跳",
    "air_cut": "空中斩",
    "rise": "上挑（Z 键，命中帧挑飞木桩）",
    "charge": "破军",
    "thrust": "前刺",
    "overhead": "下斩",
    "scoop": "捞斩",
    "guard": "格挡",
    "crouch": "下蹲",
    "focus": "蓄势强化（Q 键，动画第7帧开buff 999秒，再按取消）",
    "throw": "投掷飞刀",
    "hurt": "受击",
    "down": "倒地",
    "cut_1": "普攻一段（复用 saber F48-F53）",
    "cut_2": "普攻二段（复用 saber F54-F60）",
    "cut_3": "普攻三段（复用 saber F61-F65）",
    "cut_4": "普攻四段（复用 saber F66-F69）",
}


def load_anims():
    s = open(TRES, encoding="utf-8").read()
    matches = re.findall(
        r'\{"name": &"([^"]+)", "speed": ([\d\.]+), "loop": (\w+), "frames": \[(.*?)\]\}',
        s, re.S)
    rows = []
    for name, spd, loop, frames in matches:
        ids = [int(v) for v in re.findall(r"F(\d+)", frames)]
        frame_str = ", ".join("F%d" % v for v in ids)
        loop_cn = "循环" if loop == "true" else "单次"
        note = NOTE.get(name, "")
        note = "%s / %sfps / %s / %d帧" % (note, spd.rstrip("0").rstrip(".") if "." in spd else spd,
                                           loop_cn, len(ids))
        rows.append((name, frame_str, note))
    return rows


def build():
    rows = load_anims()
    wb = openpyxl.Workbook()
    wb.properties.title = TITLE
    ws = wb.active
    ws.title = "技能帧号"

    thin = Side(style="thin", color=XL_BORDER)
    border = Border(left=thin, right=thin, top=thin, bottom=thin)
    head_font = Font(name="微软雅黑", size=11, bold=True, color=XL_HEAD_FG)
    body_font = Font(name="微软雅黑", size=10, color=XL_TEXT)

    # 表头（第 1 行）
    headers = ["技能", "帧号", "备注"]
    for col, name in enumerate(headers, start=1):
        c = ws.cell(row=1, column=col, value=name)
        c.font = head_font
        c.fill = PatternFill("solid", fgColor=XL_HEAD_BG)
        c.alignment = Alignment(horizontal="center", vertical="center")
        c.border = border
    ws.row_dimensions[1].height = 24

    # 参考数据区：第 2 行起
    for i, (skill, frames, note) in enumerate(rows):
        r = 2 + i
        a = ws.cell(row=r, column=1, value=skill)
        b = ws.cell(row=r, column=2, value=frames)
        c = ws.cell(row=r, column=3, value=note)
        for cell in (a, b, c):
            cell.font = body_font
            cell.border = border
            cell.alignment = Alignment(vertical="center", wrap_text=True)
        a.alignment = Alignment(horizontal="left", vertical="center")
        c.alignment = Alignment(horizontal="left", vertical="center", wrap_text=True)

    data_end = 1 + len(rows)

    # 预留 5 行空白录入行：浅蓝底提示可填写
    reserve_start = data_end + 1
    reserve_end = reserve_start + 4
    for r in range(reserve_start, reserve_end + 1):
        for col in range(1, 4):
            cell = ws.cell(row=r, column=col)
            cell.font = body_font
            cell.border = border
            cell.fill = PatternFill("solid", fgColor=XL_INPUT_BG)
            cell.alignment = Alignment(horizontal="left", vertical="center", wrap_text=True)

    # 列宽
    ws.column_dimensions["A"].width = 18
    ws.column_dimensions["B"].width = 62
    ws.column_dimensions["C"].width = 46

    # 冻结表头 + 筛选（含预留行）
    ws.freeze_panes = "A2"
    ws.auto_filter.ref = "A1:C%d" % reserve_end

    wb.save(OUTPUT)
    print("saved:", OUTPUT)
    print("sheets:", wb.sheetnames, "ref_rows:", len(rows),
          "reserve:", reserve_start, "-", reserve_end)


if __name__ == "__main__":
    build()
