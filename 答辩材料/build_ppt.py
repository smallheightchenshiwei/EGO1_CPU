# -*- coding: utf-8 -*-
"""Build the final defense PPT for the EGO1 five-stage CPU project."""
from pathlib import Path
from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.enum.shapes import MSO_SHAPE
from pptx.oxml.ns import qn
from lxml import etree
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
ASSETS = HERE / "assets"
SCREENSHOT = ROOT / "doc" / "仿真记录" / "Decoder_25项测试全部通过.png"
# 原版 PPT 保留不动；脚本默认生成“最终推荐版”，避免误覆盖原版。
OUTPUT = HERE / "EGO1_32位五级流水线CPU_答辩_最终推荐版.pptx"

FONT = "Microsoft YaHei"
NAVY = RGBColor(0x17, 0x36, 0x5D)
BLUE = RGBColor(0x2E, 0x75, 0xB6)
LIGHT_BLUE = RGBColor(0xDE, 0xEA, 0xF6)
PALE_BLUE = RGBColor(0xEE, 0xF4, 0xFB)
GREEN = RGBColor(0x54, 0x82, 0x35)
LIGHT_GREEN = RGBColor(0xE2, 0xF0, 0xD9)
ORANGE = RGBColor(0xC5, 0x5A, 0x11)
LIGHT_ORANGE = RGBColor(0xFB, 0xE5, 0xD6)
YELLOW = RGBColor(0xFF, 0xF2, 0xCC)
RED = RGBColor(0xC0, 0x00, 0x00)
TEXT = RGBColor(0x22, 0x22, 0x22)
GRAY = RGBColor(0x59, 0x59, 0x59)
LIGHT_GRAY = RGBColor(0xF2, 0xF2, 0xF2)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
MID_GRAY = RGBColor(0x7F, 0x7F, 0x7F)


def rgb(hexstr):
    hexstr = hexstr.strip().lstrip('#')
    return RGBColor(int(hexstr[0:2], 16), int(hexstr[2:4], 16), int(hexstr[4:6], 16))


def style_run(run, size=16, bold=False, color=TEXT, font=FONT, italic=False):
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.italic = italic
    run.font.color.rgb = color
    run.font.name = font
    rPr = run._r.get_or_add_rPr()
    ea = rPr.find(qn('a:ea'))
    if ea is None:
        ea = etree.SubElement(rPr, qn('a:ea'))
    ea.set('typeface', font)


def add_text(slide, x, y, w, h, paragraphs, anchor=MSO_ANCHOR.TOP, margins=(0.02, 0.02, 0.02, 0.02)):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.clear()
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    tf.margin_left = Inches(margins[0])
    tf.margin_right = Inches(margins[1])
    tf.margin_top = Inches(margins[2])
    tf.margin_bottom = Inches(margins[3])
    for i, item in enumerate(paragraphs):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = item.get("align", PP_ALIGN.LEFT)
        p.space_before = Pt(item.get("space_before", 0))
        p.space_after = Pt(item.get("space_after", 4))
        p.line_spacing = item.get("line_spacing", 1.14)
        p.level = item.get("level", 0)
        text = item["text"]
        if item.get("bullet", False):
            text = "• " + text
        if item.get("subbullet", False):
            text = "   – " + text
        r = p.add_run()
        r.text = text
        style_run(r, item.get("size", 16), item.get("bold", False), item.get("color", TEXT), italic=item.get("italic", False))
    return tb


def add_rect(slide, x, y, w, h, fill, line=None, radius=False, line_width=1.0):
    shape_type = MSO_SHAPE.ROUNDED_RECTANGLE if radius else MSO_SHAPE.RECTANGLE
    s = slide.shapes.add_shape(shape_type, Inches(x), Inches(y), Inches(w), Inches(h))
    s.fill.solid()
    s.fill.fore_color.rgb = fill
    if line is None:
        s.line.fill.background()
    else:
        s.line.color.rgb = line
        s.line.width = Pt(line_width)
    try:
        s.shadow.inherit = False
    except Exception:
        pass
    if radius:
        try:
            s.adjustments[0] = 0.12
        except Exception:
            pass
    return s


def add_card(slide, x, y, w, h, title, body, fill=LIGHT_BLUE, line=BLUE, title_color=NAVY,
             title_size=18, body_size=14, body_color=TEXT):
    add_rect(slide, x, y, w, h, fill, line, radius=True, line_width=1.2)
    paras = [{"text": title, "size": title_size, "bold": True, "color": title_color, "space_after": 7}]
    for item in body:
        if isinstance(item, dict):
            d = dict(item)
            d.setdefault("size", body_size)
            d.setdefault("color", body_color)
            d.setdefault("bullet", True)
            paras.append(d)
        else:
            paras.append({"text": item, "size": body_size, "color": body_color, "bullet": True})
    add_text(slide, x + 0.18, y + 0.12, w - 0.36, h - 0.2, paras)


def add_header(slide, title, idx, total=12):
    add_rect(slide, 0, 0, 13.333, 0.85, NAVY)
    add_text(slide, 0.45, 0.15, 11.6, 0.55,
             [{"text": title, "size": 23, "bold": True, "color": WHITE}], anchor=MSO_ANCHOR.MIDDLE)
    add_text(slide, 11.95, 0.22, 1.0, 0.4,
             [{"text": "%02d / %02d" % (idx, total), "size": 11, "color": WHITE, "align": PP_ALIGN.RIGHT}],
             anchor=MSO_ANCHOR.MIDDLE)


def add_footer(slide, text="系统硬件综合设计 · 32 位五级流水线 CPU · 2026年12月"):
    add_text(slide, 0.45, 7.16, 10.5, 0.25, [{"text": text, "size": 9, "color": GRAY}])
    add_text(slide, 11.5, 7.16, 1.4, 0.25, [{"text": "EGO1 / XC7A35T", "size": 9, "color": GRAY, "align": PP_ALIGN.RIGHT}])


def add_metric(slide, x, y, w, h, big, small, fill=PALE_BLUE, line=BLUE, big_color=NAVY, big_size=28):
    add_rect(slide, x, y, w, h, fill, line, radius=True, line_width=1.0)
    add_text(slide, x + 0.08, y + 0.10, w - 0.16, h * 0.52,
             [{"text": big, "size": big_size, "bold": True, "color": big_color, "align": PP_ALIGN.CENTER}],
             anchor=MSO_ANCHOR.MIDDLE)
    add_text(slide, x + 0.08, y + h * 0.55, w - 0.16, h * 0.38,
             [{"text": small, "size": 11, "color": GRAY, "align": PP_ALIGN.CENTER}],
             anchor=MSO_ANCHOR.MIDDLE)


def add_table(slide, x, y, w, h, data, col_widths, font_size=13, header=True,
              row_height=None, first_col_bold=False, header_fill=NAVY, alt_fill=PALE_BLUE):
    rows, cols = len(data), len(data[0])
    shape = slide.shapes.add_table(rows, cols, Inches(x), Inches(y), Inches(w), Inches(h))
    table = shape.table
    table.first_row = header
    for ci, cw in enumerate(col_widths):
        table.columns[ci].width = Inches(cw)
    rh = row_height if row_height is not None else (h / rows)
    for ri in range(rows):
        table.rows[ri].height = Inches(rh)
        for ci in range(cols):
            cell = table.cell(ri, ci)
            cell.margin_left = Inches(0.07)
            cell.margin_right = Inches(0.05)
            cell.margin_top = Inches(0.03)
            cell.margin_bottom = Inches(0.03)
            cell.vertical_anchor = MSO_ANCHOR.MIDDLE
            cell.fill.solid()
            if ri == 0 and header:
                cell.fill.fore_color.rgb = header_fill
            else:
                cell.fill.fore_color.rgb = WHITE if ri % 2 == 1 else alt_fill
            tf = cell.text_frame
            tf.clear()
            tf.word_wrap = True
            p = tf.paragraphs[0]
            p.alignment = PP_ALIGN.CENTER if (ri == 0 or ci == 0) else PP_ALIGN.LEFT
            p.space_after = Pt(0)
            p.line_spacing = 1.0
            run = p.add_run()
            run.text = str(data[ri][ci])
            style_run(run, font_size,
                      bold=(header and ri == 0) or (first_col_bold and ci == 0 and ri > 0),
                      color=WHITE if (header and ri == 0) else TEXT)
    return table


def add_oval(slide, x, y, w, h, fill, line, line_width=1.5):
    s = slide.shapes.add_shape(MSO_SHAPE.OVAL, Inches(x), Inches(y), Inches(w), Inches(h))
    s.fill.solid()
    s.fill.fore_color.rgb = fill
    s.line.color.rgb = line
    s.line.width = Pt(line_width)
    try:
        s.shadow.inherit = False
    except Exception:
        pass
    return s


def add_chip(slide, x, y, w, h, text, fill=LIGHT_BLUE, line=BLUE, color=NAVY, size=14):
    s = add_rect(slide, x, y, w, h, fill, line, radius=True, line_width=1.0)
    tf = s.text_frame
    tf.clear()
    tf.word_wrap = False
    tf.margin_left = Inches(0.01)
    tf.margin_right = Inches(0.01)
    tf.margin_top = Inches(0)
    tf.margin_bottom = Inches(0)
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = text
    style_run(r, size, True, color)


def add_notes(slide, text):
    slide.notes_slide.notes_text_frame.text = text


def add_image_fit(slide, path, x, y, w, h):
    with Image.open(path) as im:
        iw, ih = im.size
    scale = min(w / iw, h / ih)
    dw, dh = iw * scale, ih * scale
    dx, dy = x + (w - dw) / 2, y + (h - dh) / 2
    slide.shapes.add_picture(str(path), Inches(dx), Inches(dy), Inches(dw), Inches(dh))


def make_presentation():
    prs = Presentation()
    prs.slide_width = Inches(13.333)
    prs.slide_height = Inches(7.5)
    blank = prs.slide_layouts[6]

    # ================= Slide 1: cover =================
    s = prs.slides.add_slide(blank)
    add_rect(s, 0, 0, 13.333, 7.5, NAVY)
    add_rect(s, 0, 0, 0.18, 7.5, BLUE)
    add_text(s, 0.85, 0.65, 11.7, 0.4,
             [{"text": "2026~2027 学年第一学期 · 系统硬件综合设计", "size": 14, "color": RGBColor(0xBD, 0xD7, 0xEE)}])
    add_text(s, 0.85, 1.65, 11.9, 1.5,
             [{"text": "基于 EGO1 的 32 位五级流水线 CPU 设计", "size": 34, "bold": True, "color": WHITE}])
    add_text(s, 0.85, 2.85, 11.8, 0.55,
             [{"text": "24 条 LoongArch 风格指令 · 五级流水线 · FPGA 实现", "size": 19, "color": RGBColor(0xDC, 0xE6, 0xF1)}])
    add_rect(s, 0.87, 3.55, 3.25, 0.04, RGBColor(0xF4, 0xB1, 0x83))
    # five-stage ribbon
    labels = ["IF 取指", "ID 译码", "EX 执行", "MEM 访存", "WB 写回"]
    for i, lab in enumerate(labels):
        x = 0.88 + i * 2.36
        add_rect(s, x, 4.1, 2.0, 0.62, RGBColor(0x2E, 0x75, 0xB6), radius=True)
        add_text(s, x, 4.1, 2.0, 0.62,
                 [{"text": lab, "size": 16, "bold": True, "color": WHITE, "align": PP_ALIGN.CENTER}],
                 anchor=MSO_ANCHOR.MIDDLE)
    add_text(s, 0.85, 5.55, 11.8, 0.45,
             [{"text": "答辩成员：A、B（最终答辩职责分工见第 8–9 页）", "size": 16, "color": WHITE}])
    add_text(s, 0.85, 6.08, 11.8, 0.45,
             [{"text": "2026 年 12 月", "size": 15, "color": RGBColor(0xBD, 0xD7, 0xEE)}])
    add_notes(s, "开场：老师好，我们的课程设计题目是基于 EGO1 的 32 位五级流水线 CPU。项目支持 24 条指令，最终完成了仿真、Vivado 实现、Bitstream 生成和第一次 FPGA 实机测试。下面按最终答辩分工汇报。")

    # ================= Slide 2: task and metrics =================
    s = prs.slides.add_slide(blank)
    add_header(s, "课程设计任务与技术指标", 2)
    add_footer(s)
    add_card(s, 0.55, 1.05, 5.55, 3.55, "设计任务", [
        "32 位精简指令集 CPU，24 条指令",
        "五级流水线：IF / ID / EX / MEM / WB",
        "正确处理数据冒险与控制冒险",
        "在 EGO1 开发板上运行自编测试程序",
        "Verilog-2001 + Vivado 2019.1 + xsim",
        "指令集：LoongArch LA32 子集",
    ], fill=LIGHT_BLUE, line=BLUE, title_size=19, body_size=15)
    add_text(s, 0.75, 4.68, 5.15, 0.28,
             [{"text": "范围：不含中断、异常、Cache、MMU 等扩展功能", "size": 11, "color": GRAY}])
    # instruction table card
    add_rect(s, 6.35, 1.05, 6.45, 3.55, LIGHT_GREEN, GREEN, radius=True, line_width=1.2)
    add_text(s, 6.55, 1.15, 6.0, 0.4,
             [{"text": "24 条指令集", "size": 19, "bold": True, "color": GREEN}])
    inst_data = [
        ["类别", "指令"],
        ["算术逻辑", "ADD.W  SUB.W  ADDI.W  SLT  AND  OR  XOR  ANDI  ORI"],
        ["移位", "SLL.W  SRL.W  SRA.W  SLLI.W"],
        ["乘除", "MUL.W  DIV.W  MOD.W"],
        ["访存", "LD.W  ST.W"],
        ["分支/跳转", "BEQ  BNE  BLT  B  BL"],
        ["常量", "LU12I.W"],
    ]
    add_table(s, 6.55, 1.6, 6.05, 2.8, inst_data, [1.15, 4.9], font_size=12, row_height=0.4)
    # metric tiles
    add_metric(s, 0.55, 4.92, 2.86, 1.05, "24 条", "指令总数")
    add_metric(s, 3.67, 4.92, 2.86, 1.05, "5 级", "流水线")
    add_metric(s, 6.79, 4.92, 2.86, 1.05, "792 PASS", "17 个 Testbench / 0 FAIL", big_size=20)
    add_metric(s, 9.91, 4.92, 2.86, 1.05, "0xA5", "FPGA 实测 LED", big_color=GREEN)
    add_text(s, 0.7, 6.25, 11.9, 0.65, [
        {"text": "测试统计口径：792 是检查项数量，不是 792 条指令；17 是 Testbench 数量。", "size": 12, "color": GRAY},
        {"text": "学号个性化数据：A = 116 项，B = 118 项，共 234 项；开发板自检程序 166 条指令、28 项检查。", "size": 12, "color": GRAY},
    ])
    add_notes(s, "先介绍任务和结果：24 条指令、五级流水线、EGO1 开发板；最终所有仿真检查通过，FPGA 实测显示 0xA5。强调 792 是检查项数量，不是指令数量。")

    # ================= Slide 3: architecture diagram =================
    s = prs.slides.add_slide(blank)
    add_header(s, "CPU 总体结构：五级流水线数据通路与控制", 3)
    add_footer(s)
    add_image_fit(s, ASSETS / "cpu_architecture.png", 0.55, 0.98, 12.22, 6.12)
    add_notes(s, "这是根据最终 RTL 模块接口绘制的总体结构图。从左到右是 IF、ID、EX、MEM、WB 五级；灰色竖条是流水线寄存器。箭头分五类：实线是数据和指令流；绿色虚线是前递；红色是分支重定向和冲刷；橙色是 load-use 暂停；蓝色是写回寄存器堆。重点指出：译码器在 ID，ALU/除法器/分支单元在 EX，数据 RAM 在 MEM，写回选择在 WB。")

    # ================= Slide 4: stages and registers =================
    s = prs.slides.add_slide(blank)
    add_header(s, "五级流水线与流水寄存器", 4)
    add_footer(s)
    data = [
        ["阶段", "主要工作", "传给下一级的关键信息"],
        ["IF 取指", "PC 给出地址；指令 ROM 读指令；PC+4", "PC、PC+4、32 位指令 → IF/ID"],
        ["ID 译码", "Decoder 译码；寄存器堆读操作数；冒险检测；WB→ID 旁路", "rs1/rs2 的值、rd、imm、控制信号 → ID/EX"],
        ["EX 执行", "前递选择操作数；ALU/MUL、Divider、Branch Unit；分支判定", "运算结果、store 数据、PC+4、控制信号 → EX/MEM"],
        ["MEM 访存", "数据 RAM 读/写；选择 ALU 结果 / 访存数据 / PC+4", "wb_data、rd、reg_we → MEM/WB"],
        ["WB 写回", "写寄存器堆；R0 保护；BL 的 PC+4 写回 r1", "写回寄存器堆"],
    ]
    add_table(s, 0.55, 1.12, 12.2, 3.95, data, [1.35, 6.25, 4.6], font_size=12.5,
              row_height=0.63, first_col_bold=True)
    add_rect(s, 0.55, 5.3, 12.2, 1.55, LIGHT_ORANGE, ORANGE, radius=True, line_width=1.2)
    add_text(s, 0.75, 5.42, 11.8, 1.3, [
        {"text": "控制信号（由 Decoder 在 ID 级生成，只保留后续阶段需要的位）", "size": 15, "bold": True, "color": ORANGE, "space_after": 4},
        {"text": "valid / alu_ctrl / alu_src_imm / wb_sel / reg_we / mem_we / mem_re / branch_type", "size": 14, "color": TEXT},
        {"text": "控制信号随 ID/EX → EX/MEM → MEM/WB 逐级传递；stall 时冻结上游并插入 bubble；flush 时清空控制。", "size": 13, "color": GRAY},
    ])
    add_notes(s, "五级流水线每级工作：IF 取指、ID 译码读寄存器、EX 计算、MEM 访存、WB 写回。流水寄存器把数据和控制信号一起传到下一拍。控制信号在 ID 级由 Decoder 产生，后面每一级只保留自己需要用的控制位。")

    # ================= Slide 5: datapath/control =================
    s = prs.slides.add_slide(blank)
    add_header(s, "数据通路与控制信号", 5)
    add_footer(s)
    add_rect(s, 0.55, 1.05, 6.0, 4.95, LIGHT_BLUE, BLUE, radius=True, line_width=1.2)
    add_text(s, 0.75, 1.15, 5.6, 0.4, [{"text": "Decoder 生成的控制信号", "size": 18, "bold": True, "color": NAVY}])
    ctrl = [
        ["信号", "作用"],
        ["alu_ctrl", "选择 ALU 操作：ADD/SUB/AND/OR/XOR/SLT/SLL/SRL/SRA/MUL；DIV/MOD 交给 divider"],
        ["alu_src_imm", "选择立即数或 rk 送入 ALU"],
        ["wb_sel", "写回数据选择：ALU / MEM / PC+4"],
        ["reg_we", "允许写寄存器堆（WB 级生效）"],
        ["mem_we/mem_re", "数据 RAM 写/读（MEM 级生效）"],
        ["branch_type", "BEQ / BNE / BLT / B / BL（EX 级生效）"],
    ]
    add_table(s, 0.75, 1.62, 5.6, 4.1, ctrl, [1.28, 4.32], font_size=11.5, row_height=0.58)
    add_card(s, 6.8, 1.05, 5.95, 4.95, "数据通路的几个关键选择", [
        "ex_src1 / ex_src2：ID/EX 锁存值 / EX/MEM 结果 / MEM/WB 写回数据三选一",
        "ALU 结果或 DIV/MOD 结果 → EX/MEM",
        "store 数据 = 前递后的 ex_src2；load 数据来自数据 RAM",
        "WB 选择：ALU 结果 / 访存数据 / BL 的 PC+4",
        "R0 恒为 0，写 r0 被寄存器堆忽略",
        "EX/MEM 级如果是 load，不把它的 ALU 结果当作数据前递",
    ], fill=LIGHT_GREEN, line=GREEN, title_size=18, body_size=13)
    add_text(s, 0.75, 6.12, 11.9, 0.35,
             [{"text": "前递只改变进入 EX 的操作数，不改变 Decoder 产生的控制信号。", "size": 13, "color": GRAY}])
    add_notes(s, "这一页解释控制信号和数据通路的对应关系：译码器给出控制信号，EX 根据前递选操作数，ALU/除法器算出结果，MEM 读写数据，WB 选择最终写回的数据。注意 R0 恒为 0，load 的 ALU 结果只是地址，不能当作数据前递。")

    # ================= Slide 6: data hazards =================
    s = prs.slides.add_slide(blank)
    add_header(s, "数据冒险处理：前递、暂停与旁路", 6)
    add_footer(s)
    add_card(s, 0.55, 1.05, 3.9, 3.82, "EX/MEM、MEM/WB 前递", [
        "前递来源：EX/MEM 结果和 MEM/WB 写回数据",
        "优先级：EX/MEM 高于 MEM/WB",
        "前递到 ALU、分支、除法器和 store 数据",
        "EX/MEM 如果是 load，不参与 EX/MEM 前递",
        "R0 不参与前递",
    ], fill=LIGHT_GREEN, line=GREEN, title_size=17, body_size=12.5)
    add_card(s, 4.7, 1.05, 3.9, 3.82, "Load-use 暂停", [
        "load 在 EX，下一条指令在 ID 且要用它的 rd",
        "暂停 1 拍：PC 和 IF/ID 保持，ID/EX 插 bubble",
        "下一拍 load 到 WB，随后从 MEM/WB 前递",
        "只暂停必要的一拍，保证正确性",
    ], fill=LIGHT_ORANGE, line=ORANGE, title_size=17, body_size=12.5)
    add_card(s, 8.85, 1.05, 3.9, 3.82, "WB→ID 旁路", [
        "解决距离 3 条指令的 RAW",
        "指令在 ID 读寄存器时，WB 级正好要写同一个寄存器",
        "把 MEM/WB 的写回数据直接旁路进 ID/EX",
        "避免读到时钟沿之前的旧值",
    ], fill=LIGHT_BLUE, line=BLUE, title_size=17, body_size=12.5)
    add_rect(s, 0.55, 5.08, 12.2, 1.75, PALE_BLUE, RGBColor(0xB4, 0xC7, 0xE7), radius=True, line_width=1.0)
    add_text(s, 0.75, 5.18, 11.8, 1.55, [
        {"text": "三个例子", "size": 15, "bold": True, "color": NAVY, "space_after": 3},
        {"text": "I1: ADD r2, r1, r3 → I2: SUB r4, r2, r5：I2 在 EX 时从 EX/MEM 前递 r2。", "size": 12.5},
        {"text": "I1: LD.W r6, 0(r2) → I2: ADD.W r7, r6, r1：load-use 暂停 1 拍，然后从 MEM/WB 前递 r6。", "size": 12.5},
        {"text": "I0 写 r1 → I1、I2 无关 → I3 在 ID 读 r1：I3 在 ID 时，WB 写回旁路把 r1 送入 ID/EX。", "size": 12.5},
    ])
    add_notes(s, "数据冒险分三种处理：前递用来减少 RAW 冒险造成的停顿；load-use 只能暂停一拍，因为 load 的数据要到 MEM 结束才出来；WB→ID 旁路解决相隔 3 条指令、写和读在同一时钟沿的 RAW。答辩时可以用例子说明。冒险专项测试 30 项全部通过。")

    # ================= Slide 7: control hazards =================
    s = prs.slides.add_slide(blank)
    add_header(s, "控制冒险处理：分支在 EX 判定并 Flush", 7)
    add_footer(s)
    flow = ["分支进入 EX", "branch_unit\n比较操作数", "taken：PC 改成目标", "清空 IF/ID 和 ID/EX"]
    for i, txt in enumerate(flow):
        x = 0.65 + i * 3.12
        add_rect(s, x, 1.15, 2.55, 0.95, LIGHT_GREEN if i < 2 else LIGHT_ORANGE,
                 GREEN if i < 2 else ORANGE, radius=True, line_width=1.2)
        add_text(s, x + 0.05, 1.15, 2.45, 0.95,
                 [{"text": txt.replace("\n", " "), "size": 14, "bold": True, "color": TEXT, "align": PP_ALIGN.CENTER}],
                 anchor=MSO_ANCHOR.MIDDLE)
        if i < 3:
            add_rect(s, x + 2.62, 1.46, 0.38, 0.32, BLUE)
    add_card(s, 0.55, 2.42, 6.1, 3.75, "什么时候跳转", [
        "BEQ / BNE / BLT：分支比较器对前递后的操作数进行比较",
        "BLT 为有符号比较；BEQ/BNE 为相等比较",
        "目标 = PC + imm；Decoder 已完成符号扩展并左移 2 位",
        "B / BL 无条件跳转；BL 把 PC+4 写入 r1",
        "不跳转时，继续执行顺序下一条指令",
    ], fill=PALE_BLUE, line=BLUE, title_size=17, body_size=13)
    add_card(s, 6.85, 2.42, 5.9, 3.75, "为什么需要 Flush", [
        "取指时已经按顺序取了分支后面的两条指令",
        "跳转成功时，它们在错误路径上，不能写寄存器或内存",
        "跳转成功：清空 IF/ID 与 ID/EX，PC 跳到目标",
        "跳转失败：不冲刷，顺序继续",
        "代价：2 个周期；本设计没有分支预测",
        "优先级：reset > stall > redirect；redirect_taken 会拉低 stall",
    ], fill=LIGHT_ORANGE, line=ORANGE, title_size=17, body_size=13)
    add_text(s, 0.75, 6.35, 11.8, 0.5,
             [{"text": "验证：tb_pipeline_cpu_branch 9 PASS；冒险专项 30 PASS（包括 load-use 分支、BL 链接值前递、错误路径 store 冲刷）。", "size": 12, "color": GRAY}])
    add_notes(s, "分支在 EX 级才判定，所以跳转成功时，已经在 IF 和 ID 的两条错误路径指令必须清掉。方法就是清空 IF/ID 和 ID/EX，并让 PC 跳到目标。因为判定比较晚，所以有 2 个周期的代价；我们没有做分支预测。错误路径上的 store 在进入 MEM 前就被清掉，因此不会写内存。")

    # ================= Slide 8: A responsibilities =================
    s = prs.slides.add_slide(blank)
    add_header(s, "A：最终答辩负责内容（12 条指令）", 8)
    add_footer(s)
    add_rect(s, 0.55, 1.05, 4.55, 4.55, LIGHT_BLUE, BLUE, radius=True, line_width=1.2)
    add_text(s, 0.75, 1.15, 4.15, 0.4,
             [{"text": "A 最终答辩负责", "size": 18, "bold": True, "color": NAVY}])
    a_list = ["ADD.W", "SUB.W", "ADDI.W", "SLT", "AND", "OR", "XOR", "MUL.W", "DIV.W", "MOD.W", "LU12I.W", "SLLI.W"]
    for i, name in enumerate(a_list):
        col, row = i % 3, i // 3
        add_chip(s, 0.75 + col * 1.35, 1.68 + row * 0.65, 1.22, 0.5, name)
    add_text(s, 0.75, 4.5, 4.15, 0.9,
             [{"text": "A 侧历史提交（Git 证据）", "size": 12, "bold": True, "color": BLUE},
              {"text": "Decoder + 25 项测试、ALU/Data RAM + 测试、单周期整机测试。", "size": 11, "color": GRAY}])
    add_card(s, 5.3, 1.05, 7.45, 4.55, "重点实现与答辩要点", [
        "ADD.W / SUB.W / ADDI.W / SLT / AND / OR / XOR：ALU 的 32 位运算；ADDI 做 12 位符号扩展；SLT 为有符号比较",
        "LU12I.W：si20 左移 12 位；SLLI.W：取 5 位移位量",
        "MUL.W：ALU 完成 32 位乘法，取低 32 位结果",
        "DIV.W / MOD.W：有符号除法器；除 0 返回 0；INT_MIN / -1 特殊处理；当前为组合逻辑，没有多周期控制",
        "路径：Decoder → ID/EX → Forwarding → ALU/Divider → EX/MEM → MEM/WB → 寄存器堆",
        "验证：basic / boundary / 随机差分 / 开发板自检；A 学号数据 116 项",
    ], fill=LIGHT_GREEN, line=GREEN, title_size=18, body_size=13)
    add_rect(s, 0.55, 5.75, 12.2, 1.18, YELLOW, RGBColor(0xBF, 0x90, 0x00), radius=True, line_width=1.0)
    add_text(s, 0.75, 5.84, 11.8, 1.0, [
        {"text": "历史口径说明：最终答辩分工 ≠ 历史代码作者归属。", "size": 13, "bold": True, "color": RGBColor(0x7F, 0x60, 0x00)},
        {"text": "DIV.W/MOD.W 的 divider.v 历史文件来自 B 分支；MUL.W/SLLI.W 的当前 ALU/Decoder 逻辑来自 A 分支。五级流水线、前递、FPGA 顶层为后期共同集成。", "size": 12, "color": TEXT},
    ])
    add_notes(s, "A 的最终答辩 12 条按新版分工。重点讲：ALU 运算、乘法和除法/取模。需要特别说明：最终答辩分工不是历史作者归属；divider.v 历史来自 B 分支，A 负责最终答辩中的 DIV/MOD 核对和讲解。不要声称自己历史编写了 divider.v。")

    # ================= Slide 9: B responsibilities =================
    s = prs.slides.add_slide(blank)
    add_header(s, "B：最终答辩负责内容（12 条指令）", 9)
    add_footer(s)
    add_rect(s, 0.55, 1.05, 4.55, 4.55, LIGHT_GREEN, GREEN, radius=True, line_width=1.2)
    add_text(s, 0.75, 1.15, 4.15, 0.4,
             [{"text": "B 最终答辩负责", "size": 18, "bold": True, "color": GREEN}])
    b_list = ["SLL.W", "SRL.W", "SRA.W", "ANDI", "ORI", "LD.W", "ST.W", "BEQ", "BNE", "BLT", "B", "BL"]
    for i, name in enumerate(b_list):
        col, row = i % 3, i // 3
        add_chip(s, 0.75 + col * 1.35, 1.68 + row * 0.65, 1.22, 0.5, name, fill=PALE_BLUE, line=GREEN, color=TEXT)
    add_text(s, 0.75, 4.5, 4.15, 0.9,
             [{"text": "B 侧历史提交（Git 证据）", "size": 12, "bold": True, "color": GREEN},
              {"text": "基本模块提交；branch_unit、divider 文件进入最终 RTL。", "size": 11, "color": GRAY}])
    add_card(s, 5.3, 1.05, 7.45, 4.55, "重点实现与答辩要点", [
        "SLL.W / SRL.W / SRA.W：ALU 移位，只用 rk 的低 5 位；SRA 用符号位填充",
        "ANDI / ORI：12 位立即数零扩展后做逻辑运算",
        "LD.W / ST.W：地址 = rj + 符号扩展立即数；数据 RAM 异步读、同步写；store 数据可前递",
        "BEQ / BNE / BLT：branch_unit 比较并决定是否跳转，目标为 PC+imm",
        "B / BL：无条件跳转；BL 把 PC+4 写入 r1；错误路径被 Flush",
        "验证：branch 9 项、data_ram 7 项、冒险专项 30 项，以及开发板自检",
    ], fill=LIGHT_ORANGE, line=ORANGE, title_size=18, body_size=13)
    add_rect(s, 0.55, 5.75, 12.2, 1.18, YELLOW, RGBColor(0xBF, 0x90, 0x00), radius=True, line_width=1.0)
    add_text(s, 0.75, 5.84, 11.8, 1.0, [
        {"text": "历史口径说明：最终答辩分工 ≠ 历史代码作者归属。", "size": 13, "bold": True, "color": RGBColor(0x7F, 0x60, 0x00)},
        {"text": "branch_unit.v、divider.v 有 B 分支历史文件证据；但 SLL/SRL/SRA、ANDI/ORI、LD/ST 的最终 ALU/Decoder/Data RAM 逻辑来自 A 分支。B 分支自己的 ALU/Decoder 版本保留在历史中，未进入最终合并。", "size": 11.5, "color": TEXT},
    ])
    add_notes(s, "B 的最终答辩 12 条按新版分工。重点讲移位、立即数逻辑、访存和分支。历史口径：B 分支有 branch_unit/divider 文件贡献，但当前最终 ALU/Decoder/Data RAM 逻辑来自 A 分支；最终答辩分工只是职责分配，不能直接说成历史作者。")

    # ================= Slide 10: simulation =================
    s = prs.slides.add_slide(blank)
    add_header(s, "仿真验证：17 个 Testbench，792 PASS / 0 FAIL", 10)
    add_footer(s)
    add_image_fit(s, SCREENSHOT, 0.55, 1.10, 5.9, 3.15)
    add_text(s, 0.65, 4.31, 5.8, 0.5,
             [{"text": "真实 Vivado 仿真截图：Decoder 25 项测试全部通过（仓库 doc/仿真记录）", "size": 10.5, "color": GRAY}])
    res = [
        ["测试类别", "PASS"],
        ["基础模块", "78"],
        ["单周期整机", "53"],
        ["流水线整机", "53"],
        ["流水线冒险专项", "30"],
        ["开发板自检程序仿真", "2"],
        ["随机差分整机", "576"],
        ["合计", "792"],
    ]
    add_table(s, 6.75, 1.10, 6.0, 3.0, res, [4.6, 1.4], font_size=12, row_height=0.37)
    add_rect(s, 0.55, 4.95, 12.2, 1.85, PALE_BLUE, RGBColor(0xB4, 0xC7, 0xE7), radius=True, line_width=1.0)
    add_text(s, 0.75, 5.05, 11.8, 1.65, [
        {"text": "统计口径与关键数据", "size": 15, "bold": True, "color": NAVY, "space_after": 2},
        {"text": "17 个 Testbench；792 PASS / 0 FAIL / 0 异常测试；0 FAIL 为实际回归结果。", "size": 12.5},
        {"text": "随机差分整机：2 阶段 ×（32 个寄存器 + 256 个数据 RAM 字）= 576 项状态比较；A 数据 116 项、B 数据 118 项，共 234 项。", "size": 12.5},
        {"text": "开发板自检程序：166 条指令、28 项检查，覆盖全部 24 条指令。792 是检查项数量，不是 792 条指令。", "size": 12.5},
    ])
    add_notes(s, "这一页展示实际仿真结果。左边是仓库里保留的真实 Vivado 截图，Decoder 25 项测试全部通过。右边是最终 17 个 Testbench 的汇总，共 792 项检查、0 失败、0 异常。576 项来自随机差分测试，比较的是寄存器和数据 RAM 状态。再次强调 792 不是指令数。如果老师问个人独立测试记录：最终 A、B 各主负责 12 条，现有 17 个 Testbench 是共享测试，没有按个人拆分的独立测试记录；不要编造。")

    # ================= Slide 11: FPGA =================
    s = prs.slides.add_slide(blank)
    add_header(s, "FPGA 开发板实现与实测结果", 11)
    add_footer(s)
    hw = [
        ["项目", "实测记录"],
        ["开发板", "依元素科技 EGO1 标准版"],
        ["FPGA", "XC7A35T-1CSG324C"],
        ["下载文件", "fpga_top.bit"],
        ["烧录方式", "Vivado Hardware Manager"],
        ["实测用户 LED", "D1～D8"],
        ["实测状态", "1010_0101（0xA5）"],
        ["结论", "第一次 FPGA 实机测试通过"],
    ]
    add_table(s, 0.55, 1.08, 6.35, 4.15, hw, [1.7, 4.65], font_size=12, row_height=0.52, first_col_bold=True)
    add_rect(s, 6.95, 1.08, 5.8, 4.15, LIGHT_GREEN, GREEN, radius=True, line_width=1.2)
    add_text(s, 7.15, 1.18, 5.4, 0.4,
             [{"text": "实测用户 LED（D1～D8）", "size": 17, "bold": True, "color": GREEN}])
    bits = [1, 0, 1, 0, 0, 1, 0, 1]
    for i, b in enumerate(bits):
        x = 7.25 + i * 0.65
        add_oval(s, x, 1.85, 0.48, 0.48, RGBColor(0x54, 0x82, 0x35) if b else RGBColor(0xD9, 0xD9, 0xD9),
                 RGBColor(0x38, 0x56, 0x23) if b else RGBColor(0xBF, 0xBF, 0xBF), line_width=1.5)
        add_text(s, x - 0.02, 2.36, 0.52, 0.25,
                 [{"text": "D%d" % (i + 1), "size": 9, "color": GRAY, "align": PP_ALIGN.CENTER}])
        add_text(s, x - 0.02, 2.58, 0.52, 0.25,
                 [{"text": str(b), "size": 11, "bold": True, "color": TEXT, "align": PP_ALIGN.CENTER}])
    add_text(s, 7.15, 2.95, 5.35, 0.55,
             [{"text": "1010_0101（0xA5）", "size": 25, "bold": True, "color": GREEN, "align": PP_ALIGN.CENTER}])
    add_text(s, 7.15, 3.52, 5.4, 0.35,
             [{"text": "按项目负责人实机实测记录绘制（非现场照片）", "size": 10.5, "color": GRAY, "align": PP_ALIGN.CENTER}])
    add_text(s, 7.15, 3.98, 5.4, 0.95, [
        {"text": "100 MHz 系统时钟 → 顶层 100 分频 → CPU 1 MHz", "size": 11.5, "color": TEXT, "space_after": 2},
        {"text": "Vivado 2019.1；WNS +7.372 ns；WHS +0.079 ns", "size": 11.5, "color": TEXT, "space_after": 2},
        {"text": "自检程序：166 条指令、28 项检查，成功签名 0xA5A5A5A5", "size": 11.5, "color": TEXT},
    ])
    add_rect(s, 0.55, 5.48, 12.2, 0.95, PALE_BLUE, RGBColor(0xB4, 0xC7, 0xE7), radius=True, line_width=1.0)
    add_text(s, 0.75, 5.56, 11.8, 0.78, [
        {"text": "实测结论：第一次 FPGA 实机测试通过；LED 状态 1010_0101 与成功签名低 8 位 0xA5 一致。", "size": 13.5, "bold": True, "color": NAVY},
        {"text": "当前 Bitstream 的顶层为 fpga_top，器件 xc7a35tcsg324-1；引脚约束与 EGO1 官方定义一致。", "size": 11.5, "color": GRAY},
    ])
    add_notes(s, "项目已经下载到 EGO1 标准版开发板，器件是 XC7A35T-1CSG324C。用 Vivado Hardware Manager 下载 fpga_top.bit 后按复位，用户 LED D1～D8 显示 1010_0101，也就是 0xA5，与自检成功的签名一致。第一次实机测试通过。")

    # ================= Slide 12: performance and summary =================
    s = prs.slides.add_slide(blank)
    add_header(s, "性能设计、验证与总结", 12)
    add_footer(s)
    add_card(s, 0.55, 1.05, 6.0, 4.1, "我们采用的几项设计", [
        "五级流水线 + 指令 ROM/数据 RAM 分开：取指与访存可重叠",
        "EX/MEM、MEM/WB 前递：减少不必要的 RAW 停顿",
        "WB→ID 旁路：解决距离 3 条指令的 RAW，避免漏前递",
        "Load-use 检测：只在必要时暂停 1 拍，保证正确性",
        "分支在 EX 解析并 Flush：控制冒险不会写错状态",
        "当前除法器是组合逻辑（无多周期）；顶层 100 分频到 1 MHz，为组合路径留时序余量",
    ], fill=LIGHT_GREEN, line=GREEN, title_size=17, body_size=12.2)
    add_card(s, 6.8, 1.05, 5.95, 4.1, "我们怎么验证、哪些还没做", [
        "定向测试：basic / boundary / branch；冒险专项 30 项",
        "随机差分：与单周期参考 CPU 逐项比较，576 项状态比较",
        "板级自检：166 条指令、28 项检查，LED 显示 0xA5",
        "全回归：17 个 Testbench，792 PASS / 0 FAIL",
        "未做 CPI/频率/面积定量对比，不宣称加速比或优化百分比",
        "未实现多周期除法、分支预测、中断/异常、Cache、MMU",
    ], fill=LIGHT_ORANGE, line=ORANGE, title_size=17, body_size=12.2)
    add_rect(s, 0.55, 5.35, 12.2, 1.42, PALE_BLUE, RGBColor(0xB4, 0xC7, 0xE7), radius=True, line_width=1.0)
    add_text(s, 0.75, 5.45, 11.8, 1.2, [
        {"text": "最终答辩分工（详见第 8–9 页）", "size": 15, "bold": True, "color": NAVY, "space_after": 3},
        {"text": "A：ADD.W / SUB.W / ADDI.W / SLT / AND / OR / XOR / MUL.W / DIV.W / MOD.W / LU12I.W / SLLI.W", "size": 11.5, "color": TEXT},
        {"text": "B：SLL.W / SRL.W / SRA.W / ANDI / ORI / LD.W / ST.W / BEQ / BNE / BLT / B / BL", "size": 11.5, "color": TEXT},
        {"text": "共同负责：总体架构、五级流水线、冒险处理、整机仿真、FPGA 下载测试、文档与答辩材料。最终答辩分工不等于历史作者归属。", "size": 10.5, "color": GRAY},
    ])
    add_text(s, 10.9, 6.82, 1.7, 0.3,
             [{"text": "谢谢！请老师指正", "size": 10.5, "color": GRAY, "align": PP_ALIGN.RIGHT}])
    add_notes(s, "性能部分只讲设计措施和功能验证，不宣称没有测过的 CPI、加速比或面积优化。实际除法器是组合逻辑，没有多周期控制；1MHz 是顶层 100 分频的结果，用于留出时序余量。最后总结分工，并强调最终答辩分工和历史作者归属分开。")

    prs.save(OUTPUT)
    print("saved", OUTPUT, "slides:", len(prs.slides))


if __name__ == "__main__":
    make_presentation()
