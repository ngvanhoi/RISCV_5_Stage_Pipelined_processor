#!/usr/bin/env python3
"""Pure-Python RV32I mini-assembler generating self-checking .hex tests for Milestone 1."""

from __future__ import annotations

from pathlib import Path

OUT_DIR = Path(__file__).resolve().parent


# --- RV32I Instruction Encoders ---
def r_type(funct7: int, rs2: int, rs1: int, funct3: int, rd: int, op: int = 0x33) -> int:
    return ((funct7 & 0x7F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 7) << 12) | ((rd & 0x1F) << 7) | (op & 0x7F)


def i_type(imm: int, rs1: int, funct3: int, rd: int, op: int) -> int:
    return ((imm & 0xFFF) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 7) << 12) | ((rd & 0x1F) << 7) | (op & 0x7F)


def s_type(imm: int, rs2: int, rs1: int, funct3: int, op: int = 0x23) -> int:
    imm11_5 = (imm >> 5) & 0x7F
    imm4_0 = imm & 0x1F
    return (imm11_5 << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 7) << 12) | (imm4_0 << 7) | (op & 0x7F)


def b_type(imm: int, rs2: int, rs1: int, funct3: int, op: int = 0x63) -> int:
    b12 = (imm >> 12) & 1
    b11 = (imm >> 11) & 1
    b10_5 = (imm >> 5) & 0x3F
    b4_1 = (imm >> 1) & 0xF
    return (b12 << 31) | (b10_5 << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 7) << 12) | (b4_1 << 8) | (b11 << 7) | (op & 0x7F)


def u_type(imm20: int, rd: int, op: int) -> int:
    return ((imm20 & 0xFFFFF) << 12) | ((rd & 0x1F) << 7) | (op & 0x7F)


def j_type(imm: int, rd: int, op: int = 0x6F) -> int:
    b20 = (imm >> 20) & 1
    b10_1 = (imm >> 1) & 0x3FF
    b11 = (imm >> 11) & 1
    b19_12 = (imm >> 12) & 0xFF
    return (b20 << 31) | (b10_1 << 21) | (b11 << 20) | (b19_12 << 12) | ((rd & 0x1F) << 7) | (op & 0x7F)


# Mnemonics
NOP = i_type(0, 0, 0, 0, 0x13)
ADD = lambda rd, r1, r2: r_type(0x00, r2, r1, 0, rd)
SUB = lambda rd, r1, r2: r_type(0x20, r2, r1, 0, rd)
SLL = lambda rd, r1, r2: r_type(0x00, r2, r1, 1, rd)
SLT = lambda rd, r1, r2: r_type(0x00, r2, r1, 2, rd)
SLTU = lambda rd, r1, r2: r_type(0x00, r2, r1, 3, rd)
XOR = lambda rd, r1, r2: r_type(0x00, r2, r1, 4, rd)
SRL = lambda rd, r1, r2: r_type(0x00, r2, r1, 5, rd)
SRA = lambda rd, r1, r2: r_type(0x20, r2, r1, 5, rd)
OR = lambda rd, r1, r2: r_type(0x00, r2, r1, 6, rd)
AND = lambda rd, r1, r2: r_type(0x00, r2, r1, 7, rd)

ADDI = lambda rd, r1, imm: i_type(imm, r1, 0, rd, 0x13)
SLTI = lambda rd, r1, imm: i_type(imm, r1, 2, rd, 0x13)
SLTIU = lambda rd, r1, imm: i_type(imm, r1, 3, rd, 0x13)
XORI = lambda rd, r1, imm: i_type(imm, r1, 4, rd, 0x13)
ORI = lambda rd, r1, imm: i_type(imm, r1, 6, rd, 0x13)
ANDI = lambda rd, r1, imm: i_type(imm, r1, 7, rd, 0x13)
SLLI = lambda rd, r1, sh: i_type(sh & 0x1F, r1, 1, rd, 0x13)
SRLI = lambda rd, r1, sh: i_type(sh & 0x1F, r1, 5, rd, 0x13)
SRAI = lambda rd, r1, sh: i_type(0x400 | (sh & 0x1F), r1, 5, rd, 0x13)

LB = lambda rd, r1, imm: i_type(imm, r1, 0, rd, 0x03)
LH = lambda rd, r1, imm: i_type(imm, r1, 1, rd, 0x03)
LW = lambda rd, r1, imm: i_type(imm, r1, 2, rd, 0x03)
LBU = lambda rd, r1, imm: i_type(imm, r1, 4, rd, 0x03)
LHU = lambda rd, r1, imm: i_type(imm, r1, 5, rd, 0x03)

SB = lambda r2, r1, imm: s_type(imm, r2, r1, 0)
SH = lambda r2, r1, imm: s_type(imm, r2, r1, 1)
SW = lambda r2, r1, imm: s_type(imm, r2, r1, 2)

BEQ = lambda r1, r2, imm: b_type(imm, r2, r1, 0)
BNE = lambda r1, r2, imm: b_type(imm, r2, r1, 1)
BLT = lambda r1, r2, imm: b_type(imm, r2, r1, 4)
BGE = lambda r1, r2, imm: b_type(imm, r2, r1, 5)
BLTU = lambda r1, r2, imm: b_type(imm, r2, r1, 6)
BGEU = lambda r1, r2, imm: b_type(imm, r2, r1, 7)

LUI = lambda rd, imm20: u_type(imm20, rd, 0x37)
AUIPC = lambda rd, imm20: u_type(imm20, rd, 0x17)
JAL = lambda rd, imm: j_type(imm, rd, 0x6F)
JALR = lambda rd, r1, imm: i_type(imm, r1, 0, rd, 0x67)


class Program:
    """Two-pass mini-assembler supporting labels and fail/pass epilogue."""

    def __init__(self) -> None:
        self.items: list = []
        self.labels: dict[str, int] = {}

    def label(self, name: str) -> None:
        self.labels[name] = len(self.items) * 4

    def emit(self, word: int) -> None:
        self.items.append(word & 0xFFFFFFFF)

    def emit_fn(self, fn) -> None:
        self.items.append(fn)

    def li(self, rd: int, val: int) -> None:
        val &= 0xFFFFFFFF
        lo = val & 0xFFF
        if lo & 0x800:
            lo -= 0x1000
        hi = ((val - lo) >> 12) & 0xFFFFF
        if hi != 0:
            self.emit(LUI(rd, hi))
            if lo != 0:
                self.emit(ADDI(rd, rd, lo))
        else:
            self.emit(ADDI(rd, 0, lo))

    def check_eq(self, reg: int, expected: int, test_id: int) -> None:
        """Compare reg == expected; jump to 'fail' with x31 = 0xDEAD0000 | test_id if mismatch."""
        self.li(30, expected)
        self.li(31, 0xDEAD0000 | test_id)
        self.emit_fn(lambda pc, L: BNE(reg, 30, L["fail"] - pc))

    def add_epilogue(self) -> None:
        # Pass: write 0xCAFE_BABE to 0x03FC
        self.label("pass")
        self.li(28, 0x03FC)
        self.li(29, 0xCAFEBABE)
        self.emit(SW(29, 28, 0))
        self.label("done")
        self.emit(JAL(0, 0))  # infinite loop

        # Fail: write x31 (0xDEAD_00xx) to 0x03FC
        self.label("fail")
        self.li(28, 0x03FC)
        self.emit(SW(31, 28, 0))
        self.emit(JAL(0, 0))

    def build(self) -> list[int]:
        out: list[int] = []
        for idx, item in enumerate(self.items):
            pc = idx * 4
            word = item(pc, self.labels) if callable(item) else item
            out.append(word & 0xFFFFFFFF)
        return out


def write_hex(path: Path, words: list[int]) -> None:
    lines = [f"{w:08x}" for w in words]
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def gen_test_rv32i_all() -> None:
    """Comprehensive test covering all 37 RV32I instructions + illegal opcode NOP."""
    p = Program()

    # 1. I-Type ALU (ADDI, SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI)
    p.emit(ADDI(1, 0, 15))        # x1 = 15
    p.emit(ADDI(2, 0, -5))        # x2 = -5 (0xFFFFFFFB)
    p.emit(SLTI(3, 2, 0))         # x3 = 1 (-5 < 0)
    p.check_eq(3, 1, 1)
    p.emit(SLTIU(3, 2, 1))        # x3 = 0 (unsigned -5 > 1)
    p.check_eq(3, 0, 2)
    p.emit(XORI(3, 1, 0x0F))      # 15 ^ 15 = 0
    p.check_eq(3, 0, 3)
    p.emit(ORI(3, 1, 0xF0))       # 0x0F | 0xF0 = 0xFF
    p.check_eq(3, 0xFF, 4)
    p.emit(ANDI(3, 1, 0x0A))      # 0x0F & 0x0A = 0x0A
    p.check_eq(3, 0x0A, 5)
    p.emit(SLLI(3, 1, 4))         # 15 << 4 = 240
    p.check_eq(3, 240, 6)
    p.emit(SRLI(3, 2, 4))         # 0xFFFFFFFB >> 4 = 0x0FFFFFFF
    p.check_eq(3, 0x0FFFFFFF, 7)
    p.emit(SRAI(3, 2, 1))         # -5 >>> 1 = -3 (0xFFFFFFFD)
    p.check_eq(3, 0xFFFFFFFD, 8)

    # 2. R-Type ALU (ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND)
    p.emit(ADD(4, 1, 2))          # 15 + (-5) = 10
    p.check_eq(4, 10, 9)
    p.emit(SUB(4, 1, 2))          # 15 - (-5) = 20
    p.check_eq(4, 20, 10)
    p.emit(ADDI(5, 0, 2))
    p.emit(SLL(4, 1, 5))          # 15 << 2 = 60
    p.check_eq(4, 60, 11)
    p.emit(SLT(4, 2, 1))          # -5 < 15 -> 1
    p.check_eq(4, 1, 12)
    p.emit(SLTU(4, 2, 1))         # 0xFFFFFFFB < 15 -> 0
    p.check_eq(4, 0, 13)
    p.emit(XOR(4, 1, 5))          # 15 ^ 2 = 13
    p.check_eq(4, 13, 14)
    p.emit(SRL(4, 2, 5))          # 0xFFFFFFFB >> 2 = 0x3FFFFFFE
    p.check_eq(4, 0x3FFFFFFE, 15)
    p.emit(SRA(4, 2, 5))          # -5 >>> 2 = -2 (0xFFFFFFFE)
    p.check_eq(4, 0xFFFFFFFE, 16)
    p.emit(OR(4, 1, 5))           # 15 | 2 = 15
    p.check_eq(4, 15, 17)
    p.emit(AND(4, 1, 5))          # 15 & 2 = 2
    p.check_eq(4, 2, 18)

    # 3. Load / Store (SW, SH, SB, LW, LH, LHU, LB, LBU)
    p.li(10, 0x0100)              # base addr
    p.li(11, 0x89ABCDEF)
    p.emit(SW(11, 10, 0))
    p.emit(LW(12, 10, 0))
    p.check_eq(12, 0x89ABCDEF, 19)
    p.emit(LB(12, 10, 0))         # 0xEF -> sign ext 0xFFFFFFEF
    p.check_eq(12, 0xFFFFFFEF, 20)
    p.emit(LBU(12, 10, 0))        # 0xEF -> zero ext 0x000000EF
    p.check_eq(12, 0x000000EF, 21)
    p.emit(LB(12, 10, 3))         # 0x89 -> sign ext 0xFFFFFF89
    p.check_eq(12, 0xFFFFFF89, 22)
    p.emit(LH(12, 10, 0))         # 0xCDEF -> 0xFFFFCDEF
    p.check_eq(12, 0xFFFFCDEF, 23)
    p.emit(LHU(12, 10, 2))        # 0x89AB -> 0x000089AB
    p.check_eq(12, 0x000089AB, 24)
    # SB & SH partial writes
    p.li(13, 0x00000055)
    p.emit(SB(13, 10, 1))         # word becomes 0x89AB55EF
    p.emit(LW(12, 10, 0))
    p.check_eq(12, 0x89AB55EF, 25)
    p.li(13, 0x00001234)
    p.emit(SH(13, 10, 2))         # word becomes 0x123455EF
    p.emit(LW(12, 10, 0))
    p.check_eq(12, 0x123455EF, 26)

    # 4. All 6 Branches (BEQ, BNE, BLT, BGE, BLTU, BGEU)
    p.emit(ADDI(14, 0, 10))
    p.emit(ADDI(15, 0, -4))
    p.emit(BEQ(14, 14, 8))        # taken
    p.emit_fn(lambda pc, L: JAL(0, L["fail"] - pc))
    p.emit(BNE(14, 15, 8))        # taken
    p.emit_fn(lambda pc, L: JAL(0, L["fail"] - pc))
    p.emit(BLT(15, 14, 8))        # -4 < 10 taken
    p.emit_fn(lambda pc, L: JAL(0, L["fail"] - pc))
    p.emit(BGE(14, 15, 8))        # 10 >= -4 taken
    p.emit_fn(lambda pc, L: JAL(0, L["fail"] - pc))
    p.emit(BLTU(14, 15, 8))       # 10 < 0xFFFFFFFC taken
    p.emit_fn(lambda pc, L: JAL(0, L["fail"] - pc))
    p.emit(BGEU(15, 14, 8))       # 0xFFFFFFFC >= 10 taken
    p.emit_fn(lambda pc, L: JAL(0, L["fail"] - pc))

    # 5. LUI, AUIPC, JAL, JALR (with odd address LSB clearing)
    p.emit(LUI(16, 0x12345))
    p.check_eq(16, 0x12345000, 27)
    p.label("auipc_here")
    p.emit(AUIPC(17, 0x00001))    # PC + 0x1000
    p.emit_fn(lambda pc, L: ADDI(18, 0, L["auipc_here"] & 0xFFF))
    p.emit(LUI(19, 0x00001))
    p.emit(ADD(18, 18, 19))
    p.emit_fn(lambda pc, L: BNE(17, 18, L["fail"] - pc))

    # JAL & JALR (odd target +1 must clear bit 0)
    p.emit_fn(lambda pc, L: JAL(20, L["jal_target"] - pc))
    p.emit_fn(lambda pc, L: JAL(0, L["fail"] - pc))
    p.label("jal_target")
    p.emit_fn(lambda pc, L: ADDI(21, 0, (L["jalr_target"] + 1) & 0xFFF))
    p.emit(JALR(22, 21, 0))
    p.emit_fn(lambda pc, L: JAL(0, L["fail"] - pc))
    p.label("jalr_target")

    # 6. Illegal instruction treated safely as NOP (no X-propagation)
    p.emit(0xFFFFFFFF)
    p.emit(ADDI(23, 0, 42))
    p.check_eq(23, 42, 28)

    p.add_epilogue()
    write_hex(OUT_DIR / "test_rv32i_all.hex", p.build())


def gen_test_hazards() -> None:
    """Targeted corner-case tests for all 5 original RTL bugs + pipeline hazards."""
    p = Program()

    # Bug 1 & 2: AUIPC where instr[19:15] == RdM (x5) -> must NOT forward x5 over PC!
    p.li(5, 0x55555555)           # Rd = x5 (in MEM when AUIPC is in EX!)
    p.label("auipc_haz")
    p.emit(AUIPC(6, 0x00005))     # bits [19:15] of imm = 5'b00101 == x5!
    p.emit_fn(lambda pc, L: ADDI(7, 0, L["auipc_haz"] & 0xFFF))
    p.emit(LUI(8, 0x00005))
    p.emit(ADD(7, 7, 8))
    p.emit_fn(lambda pc, L: BNE(6, 7, L["fail"] - pc))

    # Bug 3: JALR immediately after ADDI updating rs1 (EX->EX fwd + LSB bit-0 clear)
    p.emit_fn(lambda pc, L: ADDI(9, 0, (L["jalr_fwd_dst"] + 1) & 0xFFF))
    p.emit(JALR(10, 9, 0))        # MUST forward x9 from MEM AND clear bit 0!
    p.emit_fn(lambda pc, L: JAL(0, L["fail"] - pc))
    p.label("jalr_fwd_dst")

    # Bug 4: JAL followed immediately by reading link register ra (MEM->EX fwd must use PC+4!)
    p.label("jal_pc")
    p.emit(JAL(1, 4))             # jumps to very next instruction, x1 = jal_pc + 4
    p.emit(ADDI(11, 1, 0))        # immediately reads x1 while JAL is in MEM!
    p.emit_fn(lambda pc, L: ADDI(12, 0, (L["jal_pc"] + 4) & 0xFFF))
    p.emit_fn(lambda pc, L: BNE(11, 12, L["fail"] - pc))

    # Bug 5: LW x0 must not corrupt x0 or hang
    p.li(13, 0x0100)
    p.li(14, 0x12345678)
    p.emit(SW(14, 13, 0))
    p.emit(LW(0, 13, 0))          # load into x0
    p.emit(ADD(15, 0, 0))
    p.check_eq(15, 0, 10)

    # Load-Use Hazard -> ALU & Load-Use -> Store (SW)
    p.emit(LW(16, 13, 0))         # x16 = 0x12345678
    p.emit(ADDI(17, 16, 1))       # immediate use -> 1-cyc stall
    p.check_eq(17, 0x12345679, 11)

    p.emit(LW(18, 13, 0))         # load x18
    p.emit(SW(18, 13, 4))         # immediate store of x18 -> stall + forward
    p.emit(LW(19, 13, 4))
    p.check_eq(19, 0x12345678, 12)

    # WB -> ID Register File Bypass (distance 3)
    p.emit(ADDI(20, 0, 77))
    p.emit(NOP)
    p.emit(NOP)
    p.emit(ADD(21, 20, 20))       # reads x20 in ID while ADDI is in WB
    p.check_eq(21, 154, 13)

    # Back-to-back Branch with EX->EX forwarding
    p.emit(ADDI(22, 0, 99))
    p.emit(ADDI(23, 0, 99))
    p.emit(BEQ(22, 23, 8))        # must forward x22 (WB) and x23 (MEM) into Branch!
    p.emit_fn(lambda pc, L: JAL(0, L["fail"] - pc))

    p.add_epilogue()
    write_hex(OUT_DIR / "test_hazards.hex", p.build())


def gen_test_bubblesort() -> None:
    """Bubble Sort integration test: sorts [5, 2, 8, 1, 9] at 0x100 -> [1, 2, 5, 8, 9]."""
    p = Program()
    # Initialize array at 0x100
    p.li(5, 0x0100)
    for idx, val in enumerate([5, 2, 8, 1, 9]):
        p.emit(ADDI(6, 0, val))
        p.emit(SW(6, 5, idx * 4))

    # s0(8)=base, s1(9)=n=5, s2(18)=i, s3(19)=j
    p.li(8, 0x0100)
    p.emit(ADDI(9, 0, 5))
    p.emit(ADD(18, 0, 0))

    p.label("outer")
    p.emit(ADDI(5, 9, -1))
    p.emit_fn(lambda pc, L: BGE(18, 5, L["end_sort"] - pc))
    p.emit(ADD(19, 0, 0))

    p.label("inner")
    p.emit(SUB(5, 9, 18))
    p.emit(ADDI(5, 5, -1))
    p.emit_fn(lambda pc, L: BGE(19, 5, L["end_inner"] - pc))
    p.emit(SLLI(6, 19, 2))
    p.emit(ADD(6, 8, 6))
    p.emit(LW(7, 6, 0))
    p.emit(LW(28, 6, 4))
    p.emit_fn(lambda pc, L: BGE(28, 7, L["no_swap"] - pc))  # ble t2, t3
    p.emit(SW(28, 6, 0))
    p.emit(SW(7, 6, 4))

    p.label("no_swap")
    p.emit(ADDI(19, 19, 1))
    p.emit_fn(lambda pc, L: JAL(0, L["inner"] - pc))

    p.label("end_inner")
    p.emit(ADDI(18, 18, 1))
    p.emit_fn(lambda pc, L: JAL(0, L["outer"] - pc))

    p.label("end_sort")
    # Verify sorted array [1, 2, 5, 8, 9]
    for idx, exp in enumerate([1, 2, 5, 8, 9]):
        p.emit(LW(7, 8, idx * 4))
        p.check_eq(7, exp, 20 + idx)

    p.add_epilogue()
    write_hex(OUT_DIR / "test_bubblesort.hex", p.build())


def gen_test_uart_loopback() -> None:
    """SiFive UART MMIO test: config div=7 (8 cyc/bit), 8N1 & 8N2 TX/RX loopback."""
    p = Program()
    # s0(8) = UART_BASE = 0x1000_0000
    p.emit(LUI(8, 0x10000))

    # Verify reset values: div == 433, rxdata.empty == 1 (0x8000_0000)
    p.emit(LW(5, 8, 0x18))
    p.check_eq(5, 433, 30)
    p.emit(LW(5, 8, 0x04))
    p.check_eq(5, 0x80000000, 31)

    # Configure fast baudrate for sim: div = 7 (8 clks/bit), txen=1 (8N1), rxen=1
    p.emit(ADDI(5, 0, 7))
    p.emit(SW(5, 8, 0x18))        # div = 7
    p.emit(ADDI(5, 0, 1))
    p.emit(SW(5, 8, 0x08))        # txctrl = 1 (txen=1, nstop=0 -> 8N1)
    p.emit(SW(5, 8, 0x0C))        # rxctrl = 1 (rxen=1)

    # Transmit and receive back 3 bytes via loopback: 'H', 'I', '!'
    for idx, ch in enumerate([ord("H"), ord("I"), ord("!")]):
        # Poll txdata[31] (full) until 0 (sign bit >= 0)
        lbl_txw = f"tx_wait_{idx}"
        p.label(lbl_txw)
        p.emit(LW(6, 8, 0x00))
        p.emit_fn(lambda pc, L, lbl=lbl_txw: BLT(6, 0, L[lbl] - pc))
        # Write byte
        p.emit(ADDI(7, 0, ch))
        p.emit(SW(7, 8, 0x00))
        # Poll rxdata[31] (empty) until 0 (sign bit >= 0)
        lbl_rxw = f"rx_wait_{idx}"
        p.label(lbl_rxw)
        p.emit(LW(6, 8, 0x04))
        p.emit_fn(lambda pc, L, lbl=lbl_rxw: BLT(6, 0, L[lbl] - pc))
        # Check received byte == ch
        p.emit(ANDI(6, 6, 0xFF))
        p.check_eq(6, ch, 32 + idx)

    # Switch to 8N2 (txctrl = 3: txen=1, nstop=1) and loopback 0xA5
    p.emit(ADDI(5, 0, 3))
    p.emit(SW(5, 8, 0x08))
    p.label("tx_wait_8n2")
    p.emit(LW(6, 8, 0x00))
    p.emit_fn(lambda pc, L: BLT(6, 0, L["tx_wait_8n2"] - pc))
    p.emit(ADDI(7, 0, 0xA5))
    p.emit(SW(7, 8, 0x00))
    p.label("rx_wait_8n2")
    p.emit(LW(6, 8, 0x04))
    p.emit_fn(lambda pc, L: BLT(6, 0, L["rx_wait_8n2"] - pc))
    p.emit(ANDI(6, 6, 0xFF))
    p.check_eq(6, 0xA5, 35)

    p.add_epilogue()
    write_hex(OUT_DIR / "test_uart_loopback.hex", p.build())


def gen_test_bubblesort_uart() -> None:
    """SoC Integration: Bubble Sort [5,2,8,1,9] then print ASCII '12589' via SiFive UART."""
    p = Program()
    # Initialize array at 0x100
    p.li(5, 0x0100)
    for idx, val in enumerate([5, 2, 8, 1, 9]):
        p.emit(ADDI(6, 0, val))
        p.emit(SW(6, 5, idx * 4))

    # Bubble sort
    p.li(8, 0x0100)
    p.emit(ADDI(9, 0, 5))
    p.emit(ADD(18, 0, 0))
    p.label("outer")
    p.emit(ADDI(5, 9, -1))
    p.emit_fn(lambda pc, L: BGE(18, 5, L["end_sort"] - pc))
    p.emit(ADD(19, 0, 0))
    p.label("inner")
    p.emit(SUB(5, 9, 18))
    p.emit(ADDI(5, 5, -1))
    p.emit_fn(lambda pc, L: BGE(19, 5, L["end_inner"] - pc))
    p.emit(SLLI(6, 19, 2))
    p.emit(ADD(6, 8, 6))
    p.emit(LW(7, 6, 0))
    p.emit(LW(28, 6, 4))
    p.emit_fn(lambda pc, L: BGE(28, 7, L["no_swap"] - pc))
    p.emit(SW(28, 6, 0))
    p.emit(SW(7, 6, 4))
    p.label("no_swap")
    p.emit(ADDI(19, 19, 1))
    p.emit_fn(lambda pc, L: JAL(0, L["inner"] - pc))
    p.label("end_inner")
    p.emit(ADDI(18, 18, 1))
    p.emit_fn(lambda pc, L: JAL(0, L["outer"] - pc))

    # Configure SiFive UART (div=7 -> 8 clks/bit, txen=1, rxen=1) and send '0' + arr[i]
    p.label("end_sort")
    p.emit(LUI(20, 0x10000))      # UART_BASE
    p.emit(ADDI(5, 0, 7))
    p.emit(SW(5, 20, 0x18))       # div = 7
    p.emit(ADDI(5, 0, 1))
    p.emit(SW(5, 20, 0x08))       # txen = 1
    p.emit(SW(5, 20, 0x0C))       # rxen = 1

    # Transmit & verify via loopback each sorted digit as ASCII ('1','2','5','8','9')
    for idx, exp_digit in enumerate([1, 2, 5, 8, 9]):
        p.emit(LW(7, 8, idx * 4))
        p.emit(ADDI(7, 7, 48))    # ASCII '0' + digit
        lbl_tx = f"bs_tx_{idx}"
        p.label(lbl_tx)
        p.emit(LW(6, 20, 0x00))
        p.emit_fn(lambda pc, L, lbl=lbl_tx: BLT(6, 0, L[lbl] - pc))
        p.emit(SW(7, 20, 0x00))
        lbl_rx = f"bs_rx_{idx}"
        p.label(lbl_rx)
        p.emit(LW(6, 20, 0x04))
        p.emit_fn(lambda pc, L, lbl=lbl_rx: BLT(6, 0, L[lbl] - pc))
        p.emit(ANDI(6, 6, 0xFF))
        p.check_eq(6, 48 + exp_digit, 40 + idx)

    p.add_epilogue()
    write_hex(OUT_DIR / "test_bubblesort_uart.hex", p.build())


if __name__ == "__main__":
    gen_test_rv32i_all()
    gen_test_hazards()
    gen_test_bubblesort()
    gen_test_uart_loopback()
    gen_test_bubblesort_uart()
    print("Generated all 5 M1+M2 test .hex files")
