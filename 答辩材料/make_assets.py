# -*- coding: utf-8 -*-
"""Generate the CPU architecture illustration used by the defense PPT."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = Path(__file__).resolve().parent / "assets"
OUT.mkdir(parents=True, exist_ok=True)

W, H = 1800, 950
FONT_REG = "C:/Windows/Fonts/msyh.ttc"
FONT_BOLD = "C:/Windows/Fonts/msyhbd.ttc"

BLUE = "#1F4E79"
BLUE_LIGHT = "#DEEAF6"
BLUE_MID = "#2E75B6"
GRAY = "#F2F2F2"
GRAY_DARK = "#7F7F7F"
GREEN = "#548235"
GREEN_LIGHT = "#E2F0D9"
ORANGE = "#C55A11"
ORANGE_LIGHT = "#FCE4D6"
RED = "#C00000"
TEXT = "#222222"
WHITE = "#FFFFFF"


def font(size, bold=False):
    return ImageFont.truetype(FONT_BOLD if bold else FONT_REG, size)


def center_text(draw, xy, text, fnt, fill=TEXT):
    x, y = xy
    box = draw.textbbox((0, 0), text, font=fnt)
    w = box[2] - box[0]
    h = box[3] - box[1]
    draw.text((x - w / 2, y - h / 2 - 2), text, font=fnt, fill=fill)


def box(draw, xy, title, sub="", fill=BLUE_LIGHT, border=BLUE_MID,
        title_size=22, sub_size=15, title_color=TEXT, sub_color="#44546A"):
    x, y, w, h = xy
    draw.rounded_rectangle((x, y, x + w, y + h), radius=14, fill=fill,
                           outline=border, width=3)
    if sub:
        center_text(draw, (x + w / 2, y + h * 0.36), title, font(title_size, True), title_color)
        center_text(draw, (x + w / 2, y + h * 0.70), sub, font(sub_size), sub_color)
    else:
        center_text(draw, (x + w / 2, y + h / 2), title, font(title_size, True), title_color)


def dashed_segment(draw, p1, p2, color, width=4, dash=14, gap=9):
    x1, y1 = p1
    x2, y2 = p2
    dx, dy = x2 - x1, y2 - y1
    length = (dx * dx + dy * dy) ** 0.5
    if length == 0:
        return
    pos = 0.0
    while pos < length:
        a = pos / length
        b = min(pos + dash, length) / length
        draw.line([(x1 + dx * a, y1 + dy * a), (x1 + dx * b, y1 + dy * b)],
                  fill=color, width=width)
        pos += dash + gap


def arrow(draw, points, color, width=4, dashed=False, head=16):
    for p1, p2 in zip(points[:-1], points[1:]):
        if dashed:
            dashed_segment(draw, p1, p2, color, width)
        else:
            draw.line([p1, p2], fill=color, width=width)
    # arrow head at final segment
    x1, y1 = points[-2]
    x2, y2 = points[-1]
    dx, dy = x2 - x1, y2 - y1
    length = (dx * dx + dy * dy) ** 0.5
    if length == 0:
        return
    ux, uy = dx / length, dy / length
    px, py = -uy, ux
    hx, hy = x2 - ux * head, y2 - uy * head
    hw = head * 0.55
    draw.polygon([(x2, y2), (hx + px * hw, hy + py * hw), (hx - px * hw, hy - py * hw)],
                 fill=color)


def label(draw, xy, text, size=15, color=TEXT, bold=False, pad=3):
    x, y = xy
    fnt = font(size, bold)
    box = draw.textbbox((0, 0), text, font=fnt)
    w = box[2] - box[0]
    h = box[3] - box[1]
    draw.rectangle((x - pad, y - pad, x + w + pad, y + h + pad), fill=WHITE)
    draw.text((x, y), text, font=fnt, fill=color)
    return w, h


def stage_header(draw, xy, text):
    x, y, w, h = xy
    draw.rounded_rectangle((x, y, x + w, y + h), radius=10, fill=BLUE, outline=BLUE, width=2)
    center_text(draw, (x + w / 2, y + h / 2), text, font(23, True), WHITE)


def main():
    img = Image.new("RGB", (W, H), WHITE)
    d = ImageDraw.Draw(img)

    # Stage headers
    stage_header(d, (35, 16, 180, 42), "IF  取指")
    stage_header(d, (330, 16, 190, 42), "ID  译码")
    stage_header(d, (660, 16, 190, 42), "EX  执行")
    stage_header(d, (1000, 16, 180, 42), "MEM  访存")
    stage_header(d, (1340, 16, 180, 42), "WB  写回")

    # Pipeline registers (between stages)
    box(d, (240, 100, 56, 360), "IF/ID", "", fill=GRAY, border=GRAY_DARK, title_size=14)
    box(d, (560, 95, 56, 405), "ID/EX", "", fill=GRAY, border=GRAY_DARK, title_size=14)
    box(d, (900, 100, 56, 390), "EX/MEM", "", fill=GRAY, border=GRAY_DARK, title_size=14)
    box(d, (1230, 120, 56, 340), "MEM/WB", "", fill=GRAY, border=GRAY_DARK, title_size=14)

    # IF
    box(d, (30, 125, 190, 65), "PC", "pc.v", fill=BLUE_LIGHT)
    box(d, (30, 245, 190, 65), "指令 ROM", "inst_rom.v · 256×32", fill=BLUE_LIGHT)
    arrow(d, [(125, 190), (125, 245)], TEXT, 4)

    # ID
    box(d, (330, 110, 190, 65), "译码器", "decoder.v · 24 条指令", fill=BLUE_LIGHT)
    box(d, (330, 215, 190, 95), "寄存器堆", "regfile.v · 32×32 · r0=0", fill=BLUE_LIGHT)
    box(d, (330, 355, 190, 65), "冒险检测", "hazard_unit.v · load-use", fill=GREEN_LIGHT, border=GREEN)

    # EX
    box(d, (660, 105, 190, 65), "前递单元", "forwarding_unit.v", fill=GREEN_LIGHT, border=GREEN, title_size=20, sub_size=14)
    box(d, (660, 205, 190, 65), "ALU", "alu.v · ADD…MUL", fill=BLUE_LIGHT)
    box(d, (660, 300, 190, 65), "除法器", "divider.v · 组合 DIV/MOD", fill=BLUE_LIGHT)
    box(d, (660, 405, 190, 65), "分支单元", "branch_unit.v", fill=GREEN_LIGHT, border=GREEN)

    # MEM / WB
    box(d, (1000, 240, 190, 95), "数据 RAM", "data_ram.v · 256×32", fill=BLUE_LIGHT)
    box(d, (1330, 240, 190, 95), "写回选择", "ALU / MEM / PC+4", fill=BLUE_LIGHT)

    # Main data flow
    color = "#404040"
    arrow(d, [(220, 277), (240, 277)], color, 4)    # ROM -> IF/ID
    arrow(d, [(296, 145), (330, 145)], color, 4)    # IF/ID -> decoder
    arrow(d, [(296, 260), (330, 260)], color, 4)    # IF/ID -> regfile
    arrow(d, [(520, 145), (560, 145)], color, 4)    # decoder -> ID/EX
    arrow(d, [(520, 260), (560, 260)], color, 4)    # regfile -> ID/EX
    arrow(d, [(616, 135), (660, 135)], color, 4)    # ID/EX -> forwarding
    arrow(d, [(616, 235), (660, 235)], color, 4)    # ID/EX -> ALU
    arrow(d, [(616, 332), (660, 332)], color, 4)    # ID/EX -> divider
    arrow(d, [(616, 437), (660, 437)], color, 4)    # ID/EX -> branch
    arrow(d, [(755, 170), (755, 205)], GREEN, 4, dashed=True)  # forwarding -> ALU
    arrow(d, [(850, 237), (900, 237)], color, 4)    # ALU -> EX/MEM
    arrow(d, [(850, 332), (900, 332)], color, 4)    # divider -> EX/MEM
    arrow(d, [(956, 287), (1000, 287)], color, 4)   # EX/MEM -> DataRAM
    arrow(d, [(1190, 287), (1230, 287)], color, 4)  # DataRAM -> MEM/WB
    arrow(d, [(1286, 287), (1330, 287)], color, 4)  # MEM/WB -> WB mux

    # Forwarding feedback from EX/MEM and MEM/WB
    arrow(d, [(928, 100), (928, 78), (740, 78), (740, 105)], GREEN, 4, dashed=True)
    arrow(d, [(1258, 120), (1258, 65), (710, 65), (710, 105)], GREEN, 4, dashed=True)

    # Branch redirect / flush
    arrow(d, [(755, 470), (755, 690), (20, 690), (20, 180), (30, 180)], RED, 5, dashed=True)

    # Hazard stall
    arrow(d, [(425, 420), (425, 740), (8, 740), (8, 150), (30, 150)], ORANGE, 5, dashed=True)

    # WB -> Regfile (and WB->ID bypass)
    arrow(d, [(1425, 335), (1425, 800), (540, 800), (540, 290), (520, 290)], BLUE_MID, 4, dashed=True)

    # Labels after all long feedback arrows so they remain readable.
    label(d, (310, 700), "分支重定向 & Flush：Branch → PC；清空 IF/ID、ID/EX", 16, RED, True)
    label(d, (310, 750), "load-use 暂停：冻结 PC/IF-ID，ID/EX 插入气泡", 16, ORANGE, True)
    label(d, (950, 810), "写回寄存器堆（数据/地址）；同时提供 WB→ID 旁路", 16, BLUE_MID, True)

    # Legend
    y = 875
    d.rectangle((25, 852, W - 25, 938), fill="#F7F9FC", outline="#D9E2F3", width=2)
    # data line
    d.line([(45, y + 12), (110, y + 12)], fill=color, width=4)
    d.polygon([(110, y + 12), (96, y + 5), (96, y + 19)], fill=color)
    d.text((122, y), "数据/指令", font=font(15), fill=TEXT)
    # green
    dashed_segment(d, (250, y + 12), (315, y + 12), GREEN, 4)
    d.polygon([(315, y + 12), (301, y + 5), (301, y + 19)], fill=GREEN)
    d.text((327, y), "前递路径", font=font(15), fill=TEXT)
    # red
    dashed_segment(d, (445, y + 12), (510, y + 12), RED, 4)
    d.polygon([(510, y + 12), (496, y + 5), (496, y + 19)], fill=RED)
    d.text((522, y), "分支重定向/Flush", font=font(15), fill=TEXT)
    # orange
    dashed_segment(d, (700, y + 12), (765, y + 12), ORANGE, 4)
    d.polygon([(765, y + 12), (751, y + 5), (751, y + 19)], fill=ORANGE)
    d.text((777, y), "load-use 暂停", font=font(15), fill=TEXT)
    # blue
    dashed_segment(d, (940, y + 12), (1005, y + 12), BLUE_MID, 4)
    d.polygon([(1005, y + 12), (991, y + 5), (991, y + 19)], fill=BLUE_MID)
    d.text((1017, y), "写回", font=font(15), fill=TEXT)
    # control / notes
    d.text((1160, y), "控制信号由 Decoder 产生，随 ID/EX→EX/MEM→MEM/WB 传递", font=font(14), fill="#444444")
    d.text((45, y + 30), "说明：本图为按最终 RTL 接口绘制的答辩示意图；MEM/WB 的写回数据可由 ALU 结果、数据 RAM 或 PC+4 选择。", font=font(14), fill="#444444")

    path = OUT / "cpu_architecture.png"
    img.save(path)
    print("saved", path)


if __name__ == "__main__":
    main()
