#!/usr/bin/env python3
# =====================================================================
# gen_board_program.py
# 生成 EGO1 开发板使用的流水线 CPU 自检测试程序，并写入 rtl/inst_rom.v
#
# 用法（项目根目录）:
#   python test/gen_board_program.py
#
# 生成物:
#   rtl/inst_rom.v                256x32 指令 ROM（含完整自检测试程序）
#   test/board_program.hex        256 行十六进制机器码
#   test/board_program.lst        带 PC 与测试编号的清单
#
# 测试程序:
#   * 覆盖全部 24 条指令（ALU、移位、乘除、访存、分支、跳转、BL）
#   * 使用 BNE 比较结果与期望值；不匹配时 r31=0xE0+测试编号，跳转到结尾自循环
#   * 全部通过时 r31=0xA5A5A5A5，然后进入结尾自循环
#   * 程序不依赖任何外部输入，开发板上电/复位后自动运行
#
# 寄存器约定:
#   r0=0, r1=BL 链接寄存器, r2=被测结果, r3=期望值, r4..r7=操作数
#   r20..r22=分支测试变量, r28=数据 RAM 基址(256), r31=测试签名
# =====================================================================
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RTL_DIR = os.path.join(ROOT, 'rtl')
TEST_DIR = os.path.join(ROOT, 'test')

# ---------------- 操作码（必须与 rtl/decoder.v 一致） ----------------
OP_ADD  = 0b00000000000100000
OP_SUB  = 0b00000000000100010
OP_SLT  = 0b00000000000100100
OP_AND  = 0b00000000000101001
OP_OR   = 0b00000000000101010
OP_XOR  = 0b00000000000101011
OP_SLL  = 0b00000000000101110
OP_SRL  = 0b00000000000101111
OP_SRA  = 0b00000000000110000
OP_MUL  = 0b00000000000111000
OP_DIV  = 0b00000000001000000
OP_MOD  = 0b00000000001000001

OP_ADDI = 0b0000001010
OP_ANDI = 0b0000001101
OP_ORI  = 0b0000001110
OP_LD   = 0b0010100010
OP_ST   = 0b0010100110
OP_BEQ  = 0b010110
OP_BNE  = 0b010111
OP_BLT  = 0b011000
OP_B    = 0b010100
OP_BL   = 0b010101


def enc_r(op, rd, rj, rk):
    return ((op & 0x1FFFF) << 15) | ((rk & 0x1F) << 10) | ((rj & 0x1F) << 5) | (rd & 0x1F)


def enc_i12(op, rd, rj, imm):
    return ((op & 0x3FF) << 22) | ((imm & 0xFFF) << 10) | ((rj & 0x1F) << 5) | (rd & 0x1F)


def enc_lu12i(rd, imm20):
    return (0b0001010 << 25) | ((imm20 & 0xFFFFF) << 5) | (rd & 0x1F)


def enc_slli(rd, rj, shamt):
    return (0b00000000010000001 << 15) | ((shamt & 0x1F) << 10) | ((rj & 0x1F) << 5) | (rd & 0x1F)


class Asm:
    def __init__(self):
        self.words = []
        self.labels = {}
        self.fixups = []
        self.test_id = 0
        self.tests = []
        self.label_id = 0

    # ---- 基础输出 ----
    def pc(self):
        return len(self.words) * 4

    def emit(self, word):
        self.words.append(word & 0xFFFFFFFF)
        return len(self.words) - 1

    def label(self, name):
        if name in self.labels:
            raise ValueError('duplicate label: ' + name)
        self.labels[name] = self.pc()

    def new_label(self, prefix='L'):
        self.label_id += 1
        return '%s%d' % (prefix, self.label_id)

    # ---- 带标签修正的分支 ----
    def b16(self, op, rj, rd, label):
        idx = len(self.words)
        self.emit(0)
        self.fixups.append(('b16', idx, op, rj, rd, label))
        return idx

    def b26(self, op, label):
        idx = len(self.words)
        self.emit(0)
        self.fixups.append(('b26', idx, op, label))
        return idx

    def resolve(self):
        for fx in self.fixups:
            if fx[0] == 'b16':
                _, idx, op, rj, rd, label = fx
                target = self.labels[label]
                delta = target - idx * 4
                if delta % 4 != 0:
                    raise ValueError('unaligned branch target')
                off = delta // 4
                if not (-32768 <= off <= 32767):
                    raise ValueError('B16 branch out of range: ' + label)
                self.words[idx] = (op << 26) | ((off & 0xFFFF) << 10) | (rj << 5) | rd
            else:
                _, idx, op, label = fx
                target = self.labels[label]
                delta = target - idx * 4
                if delta % 4 != 0:
                    raise ValueError('unaligned branch target')
                off = delta // 4
                if not (-(1 << 25) <= off < (1 << 25)):
                    raise ValueError('B26 branch out of range: ' + label)
                off &= 0x3FFFFFF
                self.words[idx] = (op << 26) | ((off & 0xFFFF) << 10) | ((off >> 16) & 0x3FF)

    # ---- 常用生成片段 ----
    def load_const(self, rd, value):
        """用尽量少且不含该被测指令的指令，把 32 位常量装入 rd。"""
        value &= 0xFFFFFFFF
        signed = value if value < 0x80000000 else value - 0x100000000
        if -2048 <= signed <= 2047:
            self.emit(enc_i12(OP_ADDI, rd, 0, value & 0xFFF))
        else:
            self.emit(enc_lu12i(rd, (value >> 12) & 0xFFFFF))
            if (value & 0xFFF) != 0:
                self.emit(enc_i12(OP_ORI, rd, rd, value & 0xFFF))

    def fail_code(self, test_id):
        code = 0xE0 + test_id
        if code > 0xFF:
            raise ValueError('too many tests for 8-bit fail code')
        return code

    def check(self, actual, expected, desc):
        """在结尾自循环处检测失败；通过则继续执行。"""
        self.test_id += 1
        self.tests.append((self.test_id, desc))
        self.emit(enc_i12(OP_ADDI, 31, 0, self.fail_code(self.test_id)))
        self.b16(OP_BNE, actual, expected, 'end_loop')


def build_program():
    a = Asm()

    # 数据 RAM 基址 = 256 字节（字地址 64）
    a.emit(enc_i12(OP_ADDI, 28, 0, 256))

    # ---------------- 1. ADDI.W ----------------
    a.emit(enc_i12(OP_ADDI, 2, 0, 123))
    a.emit(enc_lu12i(3, 0))
    a.emit(enc_i12(OP_ORI, 3, 3, 123))
    a.check(2, 3, 'ADDI.W')

    # ---------------- 2. LU12I.W ----------------
    a.emit(enc_lu12i(2, 0xABC))
    a.emit(enc_i12(OP_ORI, 3, 0, 0xABC))
    a.emit(enc_slli(3, 3, 12))
    a.check(2, 3, 'LU12I.W')

    # ---------------- 3. ADD.W ----------------
    a.emit(enc_i12(OP_ADDI, 4, 0, 100))
    a.emit(enc_i12(OP_ADDI, 5, 0, -7))
    a.emit(enc_r(OP_ADD, 2, 4, 5))
    a.load_const(3, 93)
    a.check(2, 3, 'ADD.W')

    # ---------------- 4. SUB.W ----------------
    a.emit(enc_i12(OP_ADDI, 4, 0, 5))
    a.emit(enc_i12(OP_ADDI, 5, 0, 9))
    a.emit(enc_r(OP_SUB, 2, 4, 5))
    a.load_const(3, -4)
    a.check(2, 3, 'SUB.W')

    # ---------------- 5. SLT（有符号，真/假） ----------------
    a.emit(enc_i12(OP_ADDI, 4, 0, -5))
    a.emit(enc_i12(OP_ADDI, 5, 0, 3))
    a.emit(enc_r(OP_SLT, 2, 4, 5))
    a.load_const(3, 1)
    a.check(2, 3, 'SLT true (signed)')
    a.emit(enc_r(OP_SLT, 2, 5, 4))
    a.load_const(3, 0)
    a.check(2, 3, 'SLT false (signed)')

    # ---------------- 6. 逻辑运算 ----------------
    a.emit(enc_i12(OP_ADDI, 4, 0, 0x0F0))
    a.emit(enc_i12(OP_ADDI, 5, 0, 0x0AA))
    a.emit(enc_r(OP_AND, 2, 4, 5))
    a.load_const(3, 0x0A0)
    a.check(2, 3, 'AND')

    a.emit(enc_i12(OP_ADDI, 5, 0, 0x00F))
    a.emit(enc_r(OP_OR, 2, 4, 5))
    a.load_const(3, 0x0FF)
    a.check(2, 3, 'OR')

    a.emit(enc_i12(OP_ADDI, 5, 0, 0x0FF))
    a.emit(enc_r(OP_XOR, 2, 4, 5))
    a.load_const(3, 0x00F)
    a.check(2, 3, 'XOR')

    # ---------------- 7. 移位 ----------------
    a.emit(enc_i12(OP_ADDI, 4, 0, 3))
    a.emit(enc_i12(OP_ADDI, 5, 0, 4))
    a.emit(enc_r(OP_SLL, 2, 4, 5))
    a.load_const(3, 0x30)
    a.check(2, 3, 'SLL.W')

    a.emit(enc_lu12i(4, 0x80000))        # 0x80000000
    a.emit(enc_i12(OP_ADDI, 5, 0, 31))
    a.emit(enc_r(OP_SRL, 2, 4, 5))
    a.load_const(3, 1)
    a.check(2, 3, 'SRL.W')

    a.emit(enc_r(OP_SRA, 2, 4, 5))
    a.load_const(3, -1)
    a.check(2, 3, 'SRA.W')

    a.emit(enc_i12(OP_ADDI, 4, 0, 7))
    a.emit(enc_slli(2, 4, 4))
    a.load_const(3, 112)
    a.check(2, 3, 'SLLI.W')

    # ---------------- 8. 乘除法 ----------------
    a.emit(enc_i12(OP_ADDI, 4, 0, -7))
    a.emit(enc_i12(OP_ADDI, 5, 0, 6))
    a.emit(enc_r(OP_MUL, 2, 4, 5))
    a.load_const(3, -42)
    a.check(2, 3, 'MUL.W')

    a.emit(enc_i12(OP_ADDI, 5, 0, 3))
    a.emit(enc_r(OP_DIV, 2, 4, 5))
    a.load_const(3, -2)
    a.check(2, 3, 'DIV.W')

    a.emit(enc_r(OP_MOD, 2, 4, 5))
    a.load_const(3, -1)
    a.check(2, 3, 'MOD.W')

    # ---------------- 9. 立即数逻辑 ----------------
    a.emit(enc_i12(OP_ADDI, 4, 0, 0x0F3))
    a.emit(enc_i12(OP_ANDI, 2, 4, 0x00F))
    a.load_const(3, 0x003)
    a.check(2, 3, 'ANDI')

    a.emit(enc_i12(OP_ORI, 2, 4, 0x00C))
    a.load_const(3, 0x0FF)
    a.check(2, 3, 'ORI')

    # ---------------- 10. ST.W / LD.W ----------------
    a.emit(enc_i12(OP_ADDI, 4, 0, 0x123))
    a.emit(enc_i12(OP_ST, 4, 28, 4))     # mem[65] = 0x123
    a.emit(enc_i12(OP_LD, 2, 28, 4))
    a.load_const(3, 0x123)
    a.check(2, 3, 'ST.W / LD.W')

    # ---------------- 11. 条件分支 ----------------
    # BEQ taken
    lab = a.new_label()
    a.emit(enc_i12(OP_ADDI, 20, 0, 5))
    a.emit(enc_i12(OP_ADDI, 21, 0, 5))
    a.emit(enc_i12(OP_ADDI, 22, 0, 0))
    a.b16(OP_BEQ, 20, 21, lab)
    a.emit(enc_i12(OP_ADDI, 22, 0, 1))
    a.label(lab)
    a.load_const(3, 0)
    a.check(22, 3, 'BEQ taken')

    # BEQ not taken
    lab = a.new_label()
    a.emit(enc_i12(OP_ADDI, 20, 0, 5))
    a.emit(enc_i12(OP_ADDI, 21, 0, 6))
    a.emit(enc_i12(OP_ADDI, 22, 0, 0))
    a.b16(OP_BEQ, 20, 21, lab)
    a.emit(enc_i12(OP_ADDI, 22, 0, 7))
    a.label(lab)
    a.load_const(3, 7)
    a.check(22, 3, 'BEQ not taken')

    # BNE taken
    lab = a.new_label()
    a.emit(enc_i12(OP_ADDI, 20, 0, 5))
    a.emit(enc_i12(OP_ADDI, 21, 0, 6))
    a.emit(enc_i12(OP_ADDI, 22, 0, 0))
    a.b16(OP_BNE, 20, 21, lab)
    a.emit(enc_i12(OP_ADDI, 22, 0, 1))
    a.label(lab)
    a.load_const(3, 0)
    a.check(22, 3, 'BNE taken')

    # BNE not taken
    lab = a.new_label()
    a.emit(enc_i12(OP_ADDI, 20, 0, 5))
    a.emit(enc_i12(OP_ADDI, 21, 0, 5))
    a.emit(enc_i12(OP_ADDI, 22, 0, 0))
    a.b16(OP_BNE, 20, 21, lab)
    a.emit(enc_i12(OP_ADDI, 22, 0, 7))
    a.label(lab)
    a.load_const(3, 7)
    a.check(22, 3, 'BNE not taken')

    # BLT taken (-5 < 3)
    lab = a.new_label()
    a.emit(enc_i12(OP_ADDI, 20, 0, -5))
    a.emit(enc_i12(OP_ADDI, 21, 0, 3))
    a.emit(enc_i12(OP_ADDI, 22, 0, 0))
    a.b16(OP_BLT, 20, 21, lab)
    a.emit(enc_i12(OP_ADDI, 22, 0, 1))
    a.label(lab)
    a.load_const(3, 0)
    a.check(22, 3, 'BLT taken')

    # BLT not taken (5 < -5 is false)
    lab = a.new_label()
    a.emit(enc_i12(OP_ADDI, 20, 0, 5))
    a.emit(enc_i12(OP_ADDI, 21, 0, -5))
    a.emit(enc_i12(OP_ADDI, 22, 0, 0))
    a.b16(OP_BLT, 20, 21, lab)
    a.emit(enc_i12(OP_ADDI, 22, 0, 7))
    a.label(lab)
    a.load_const(3, 7)
    a.check(22, 3, 'BLT not taken')

    # ---------------- 12. 无条件跳转 B ----------------
    lab = a.new_label()
    a.emit(enc_i12(OP_ADDI, 22, 0, 0))
    a.b26(OP_B, lab)
    a.emit(enc_i12(OP_ADDI, 22, 0, 1))
    a.label(lab)
    a.load_const(3, 0)
    a.check(22, 3, 'B unconditional')

    # ---------------- 13. BL（链接值为 PC+4，同时跳过错误路径） ----------------
    a.emit(enc_i12(OP_ADDI, 22, 0, 0))
    bl_idx = a.b26(OP_BL, 'bl_target')
    a.emit(enc_i12(OP_ADDI, 22, 0, 1))
    a.label('bl_target')
    a.load_const(3, bl_idx * 4 + 4)
    a.check(1, 3, 'BL link value')
    a.load_const(3, 0)
    a.check(22, 3, 'BL skips wrong path')

    # ---------------- 14. 全部通过，写入签名，进入自循环 ----------------
    a.emit(enc_lu12i(31, 0xA5A5A))
    a.emit(enc_i12(OP_ORI, 31, 31, 0x5A5))
    a.label('end_loop')
    a.b26(OP_B, 'end_loop')

    a.resolve()
    return a


def write_rom(a):
    words = a.words[:]
    if len(words) > 256:
        raise ValueError('program too large: %d words' % len(words))
    while len(words) < 256:
        words.append(0)

    lines = []
    lines.append('`timescale 1ns/1ps')
    lines.append('')
    lines.append('// =====================================================================')
    lines.append('// inst_rom.v')
    lines.append('// 256 x 32 指令 ROM。默认内容为 EGO1 开发板自检测试程序，')
    lines.append('// 由 test/gen_board_program.py 自动生成，请勿手工修改程序内容。')
    lines.append('//')
    lines.append('// 通过条件: 全部 24 条指令的自检通过后 r31 = 0xA5A5A5A5，')
    lines.append('// 否则 r31 = 0xE0 + 失败的测试编号 (0xE1..0xFC)。')
    lines.append('// 仿真测试可在运行时通过层次化路径改写 rom 数组。')
    lines.append('// =====================================================================')
    lines.append('module inst_rom (')
    lines.append('    input  [31:0] addr,    // 字节地址')
    lines.append('    output [31:0] inst     // 读取的 32 位指令')
    lines.append(');')
    lines.append('')
    lines.append('    reg [31:0] rom [0:255];')
    lines.append('    integer i;')
    lines.append('')
    lines.append('    initial begin')
    lines.append('        for (i = 0; i < 256; i = i + 1)')
    lines.append("            rom[i] = 32'h00000000;")
    lines.append('')
    for idx, w in enumerate(words):
        if w != 0:
            lines.append("        rom[%d] = 32'h%08X;" % (idx, w))
    lines.append('    end')
    lines.append('')
    lines.append('    assign inst = rom[addr[9:2]];')
    lines.append('')
    lines.append('endmodule')
    lines.append('')

    with open(os.path.join(RTL_DIR, 'inst_rom.v'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(lines))

    with open(os.path.join(TEST_DIR, 'board_program.hex'), 'w', encoding='ascii', newline='\n') as f:
        for w in words:
            f.write('%08X\n' % w)

    # 清单: PC + 机器码 + 被测指令（通过测试编号注释定位）
    with open(os.path.join(TEST_DIR, 'board_program.lst'), 'w', encoding='ascii', newline='\n') as f:
        f.write('; EGO1 board self-test program, %d instructions\n' % len(a.words))
        for idx, w in enumerate(a.words):
            f.write('%04X: %08X\n' % (idx * 4, w))
        f.write('\n; tests:\n')
        for tid, desc in a.tests:
            f.write('; fail code 0x%02X : test %d : %s\n' % (0xE0 + tid, tid, desc))

    return len(a.words), len(a.tests)


def main():
    a = build_program()
    n_instr, n_tests = write_rom(a)
    print('generated %d instructions, %d self-checks' % (n_instr, n_tests))
    print('total words used: %d / 256' % len(a.words))
    print('pass signature: 0xA5A5A5A5, fail codes: 0xE0 + test_id')
    print('wrote rtl/inst_rom.v, test/board_program.hex, test/board_program.lst')


if __name__ == '__main__':
    main()
