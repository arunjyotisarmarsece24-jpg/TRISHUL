"""
TRISHUL RV32I Mini-Assembler & Firmware Generator
Generates machine-code hex (`trishul_firmware.hex`) executed by `trishul_rv32i_core.sv`
to test BRAM, LFSR/BIST, Cybersecurity PQC NTT (q=3329), and HFT Quant Risk Engine.
"""

from pathlib import Path
from typing import Dict, List, Tuple


REG_MAP: Dict[str, int] = {
    "zero": 0, "ra": 1, "sp": 2, "gp": 3, "tp": 4,
    "t0": 5, "t1": 6, "t2": 7,
    "s0": 8, "fp": 8, "s1": 9,
    "a0": 10, "a1": 11, "a2": 12, "a3": 13, "a4": 14, "a5": 15, "a6": 16, "a7": 17,
    "s2": 18, "s3": 19, "s4": 20, "s5": 21, "s6": 22, "s7": 23, "s8": 24, "s9": 25, "s10": 26, "s11": 27,
    "t3": 28, "t4": 29, "t5": 30, "t6": 31,
}
for idx in range(32):
    REG_MAP[f"x{idx}"] = idx


def _u32(val: int) -> int:
    return val & 0xFFFFFFFF


def _enc_r(funct7: int, rs2: int, rs1: int, funct3: int, rd: int, opcode: int = 0x33) -> int:
    return ((funct7 & 0x7F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x7) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)


def _enc_i(imm: int, rs1: int, funct3: int, rd: int, opcode: int) -> int:
    return ((imm & 0xFFF) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x7) << 12) | \
           ((rd & 0x1F) << 7) | (opcode & 0x7F)


def _enc_s(imm: int, rs2: int, rs1: int, funct3: int, opcode: int = 0x23) -> int:
    imm12 = imm & 0xFFF
    return (((imm12 >> 5) & 0x7F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x7) << 12) | ((imm12 & 0x1F) << 7) | (opcode & 0x7F)


def _enc_b(imm: int, rs2: int, rs1: int, funct3: int, opcode: int = 0x63) -> int:
    if imm % 2 != 0:
        raise ValueError(f"Branch offset must be even, got {imm}")
    imm13 = imm & 0x1FFF
    b12 = (imm13 >> 12) & 0x1
    b11 = (imm13 >> 11) & 0x1
    b10_5 = (imm13 >> 5) & 0x3F
    b4_1 = (imm13 >> 1) & 0xF
    return (b12 << 31) | (b10_5 << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x7) << 12) | (b4_1 << 8) | (b11 << 7) | (opcode & 0x7F)


def _enc_u(imm20: int, rd: int, opcode: int) -> int:
    return ((imm20 & 0xFFFFF) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)


def _enc_j(imm: int, rd: int, opcode: int = 0x6F) -> int:
    if imm % 2 != 0:
        raise ValueError(f"JAL offset must be even, got {imm}")
    imm21 = imm & 0x1FFFFF
    b20 = (imm21 >> 20) & 0x1
    b10_1 = (imm21 >> 1) & 0x3FF
    b11 = (imm21 >> 11) & 0x1
    b19_12 = (imm21 >> 12) & 0xFF
    return (b20 << 31) | (b10_1 << 21) | (b11 << 20) | (b19_12 << 12) | \
           ((rd & 0x1F) << 7) | (opcode & 0x7F)


class RV32IBuilder:
    """Two-pass RV32I assembler supporting labels and li pseudo-instructions."""

    def __init__(self) -> None:
        self.ops: List[Tuple[str, Tuple]] = []
        self.labels: Dict[str, int] = {}

    def label(self, name: str) -> None:
        self.ops.append(("LABEL", (name,)))

    def lui(self, rd: str, imm20: int) -> None:
        self.ops.append(("LUI", (REG_MAP[rd], imm20)))

    def addi(self, rd: str, rs1: str, imm: int) -> None:
        self.ops.append(("ADDI", (REG_MAP[rd], REG_MAP[rs1], imm)))

    def andi(self, rd: str, rs1: str, imm: int) -> None:
        self.ops.append(("ANDI", (REG_MAP[rd], REG_MAP[rs1], imm)))

    def add(self, rd: str, rs1: str, rs2: str) -> None:
        self.ops.append(("ADD", (REG_MAP[rd], REG_MAP[rs1], REG_MAP[rs2])))

    def sub(self, rd: str, rs1: str, rs2: str) -> None:
        self.ops.append(("SUB", (REG_MAP[rd], REG_MAP[rs1], REG_MAP[rs2])))

    def lw(self, rd: str, rs1: str, offset: int = 0) -> None:
        self.ops.append(("LW", (REG_MAP[rd], REG_MAP[rs1], offset)))

    def sw(self, rs2: str, rs1: str, offset: int = 0) -> None:
        self.ops.append(("SW", (REG_MAP[rs2], REG_MAP[rs1], offset)))

    def beq(self, rs1: str, rs2: str, target: str) -> None:
        self.ops.append(("BEQ", (REG_MAP[rs1], REG_MAP[rs2], target)))

    def bne(self, rs1: str, rs2: str, target: str) -> None:
        self.ops.append(("BNE", (REG_MAP[rs1], REG_MAP[rs2], target)))

    def jal(self, rd: str, target: str) -> None:
        self.ops.append(("JAL", (REG_MAP[rd], target)))

    def li(self, rd: str, val: int) -> None:
        val32 = _u32(val)
        lo = val32 & 0xFFF
        if lo >= 0x800:
            lo_signed = lo - 0x1000
            hi = ((val32 >> 12) + 1) & 0xFFFFF
        else:
            lo_signed = lo
            hi = (val32 >> 12) & 0xFFFFF
        if hi == 0 and -2048 <= val <= 2047:
            self.addi(rd, "zero", val)
        else:
            self.lui(rd, hi)
            if lo_signed != 0:
                self.addi(rd, rd, lo_signed)

    def build(self) -> List[int]:
        # Pass 1: compute byte addresses
        pc = 0
        self.labels.clear()
        for op, args in self.ops:
            if op == "LABEL":
                self.labels[args[0]] = pc
            else:
                pc += 4

        # Pass 2: encode machine words
        words: List[int] = []
        pc = 0
        for op, args in self.ops:
            if op == "LABEL":
                continue
            if op == "LUI":
                rd, imm20 = args
                words.append(_enc_u(imm20, rd, 0x37))
            elif op == "ADDI":
                rd, rs1, imm = args
                words.append(_enc_i(imm, rs1, 0x0, rd, 0x13))
            elif op == "ANDI":
                rd, rs1, imm = args
                words.append(_enc_i(imm, rs1, 0x7, rd, 0x13))
            elif op == "ADD":
                rd, rs1, rs2 = args
                words.append(_enc_r(0x00, rs2, rs1, 0x0, rd))
            elif op == "SUB":
                rd, rs1, rs2 = args
                words.append(_enc_r(0x20, rs2, rs1, 0x0, rd))
            elif op == "LW":
                rd, rs1, off = args
                words.append(_enc_i(off, rs1, 0x2, rd, 0x03))
            elif op == "SW":
                rs2, rs1, off = args
                words.append(_enc_s(off, rs2, rs1, 0x2))
            elif op == "BEQ":
                rs1, rs2, target = args
                words.append(_enc_b(self.labels[target] - pc, rs2, rs1, 0x0))
            elif op == "BNE":
                rs1, rs2, target = args
                words.append(_enc_b(self.labels[target] - pc, rs2, rs1, 0x1))
            elif op == "JAL":
                rd, target = args
                words.append(_enc_j(self.labels[target] - pc, rd))
            else:
                raise ValueError(f"Unknown op {op}")
            pc += 4
        return words


def build_trishul_firmware() -> List[int]:
    """
    Build verified TRISHUL SoC firmware:
      1. Run PQC Forward CT NTT butterfly: a=1234, b=2345, omega=17 (mod 3329)
         Expected: t=(2345*17)%3329=3246, even=(1234+3246)%3329=1151, odd=(1234-3246)%3329=1317
      2. Run PQC Inverse GS NTT butterfly: a=1000, b=500, omega=1729 (mod 3329)
         Expected: even=1500, odd=(500*1729)%3329=2359
      3. Run HFT Quant Risk Engine across 3 ticks:
         - Tick 1: price=100.0 (Q16=0x00640000) -> baseline HOLD
         - Tick 2: price=108.0 (Q16=0x006C0000), qty=10 -> BUY approved (status bit0=1, bit1=1)
         - Tick 3: price=999.0 (Q16=0x03E70000), qty=10 -> REJECTED by collar (bit5=1, approved=0)
      4. Step LFSR TRNG, store telemetry in BRAM [0x400..0x414], and halt with exit_code=0.
    """
    asm = RV32IBuilder()

    # Base addresses
    asm.li("s0", 0x10000000)  # SYS / LFSR / BIST
    asm.li("s1", 0x20000000)  # PQC NTT
    asm.li("s2", 0x30000000)  # HFT Quant Risk
    asm.li("s3", 0x40000000)  # Halt mailbox
    asm.li("s4", 0x00000400)  # BRAM telemetry scratchpad

    # --- 1. Step LFSR TRNG ---
    asm.sw("zero", "s0", 0x04)
    asm.lw("t0", "s0", 0x04)
    asm.sw("t0", "s4", 0x00)

    # --- 2. PQC Forward NTT (a=1234, b=2345, omega=17, inv=0) ---
    asm.li("t0", 1234)
    asm.sw("t0", "s1", 0x00)
    asm.li("t0", 2345)
    asm.sw("t0", "s1", 0x04)
    asm.li("t0", 17)
    asm.sw("t0", "s1", 0x08)
    asm.li("t0", 1)  # start=1, inv=0
    asm.sw("t0", "s1", 0x0C)

    asm.label("wait_ntt_fwd")
    asm.lw("t0", "s1", 0x0C)
    asm.andi("t1", "t0", 1)
    asm.beq("t1", "zero", "wait_ntt_fwd")

    asm.lw("t0", "s1", 0x10)
    asm.sw("t0", "s4", 0x04)
    q = 3329
    fwd_t = (2345 * 17) % q
    fwd_e = (1234 + fwd_t) % q
    fwd_o = (1234 - fwd_t) % q
    asm.li("t1", (fwd_o << 16) | fwd_e)
    asm.bne("t0", "t1", "fail_ntt_fwd")

    # --- 3. PQC Inverse GS NTT (a=1000, b=500, omega=1729, inv=1) ---
    asm.li("t0", 1000)
    asm.sw("t0", "s1", 0x00)
    asm.li("t0", 500)
    asm.sw("t0", "s1", 0x04)
    asm.li("t0", 1729)
    asm.sw("t0", "s1", 0x08)
    asm.li("t0", 3)  # start=1, inv=1
    asm.sw("t0", "s1", 0x0C)

    asm.label("wait_ntt_inv")
    asm.lw("t0", "s1", 0x0C)
    asm.andi("t1", "t0", 1)
    asm.beq("t1", "zero", "wait_ntt_inv")

    asm.lw("t0", "s1", 0x10)
    asm.sw("t0", "s4", 0x08)
    inv_e = (1000 + 500) % q
    inv_o = ((1000 - 500) * 1729) % q
    asm.li("t1", (inv_o << 16) | inv_e)
    asm.bne("t0", "t1", "fail_ntt_inv")

    # --- 4. HFT Quant Alpha + Pre-Trade Risk Engine ---
    # Configure limits: max_qty=50, max_pos=200, min_px=90.0, max_px=150.0, spread=0.5
    asm.li("t0", 10)
    asm.sw("t0", "s2", 0x04)   # order_qty = 10
    asm.sw("zero", "s2", 0x08) # current_pos = 0
    asm.li("t0", 50)
    asm.sw("t0", "s2", 0x0C)   # max_order_qty = 50
    asm.li("t0", 200)
    asm.sw("t0", "s2", 0x10)   # max_position = 200
    asm.li("t0", 90 << 16)
    asm.sw("t0", "s2", 0x14)   # min_price_q16 = 90.0
    asm.li("t0", 150 << 16)
    asm.sw("t0", "s2", 0x18)   # max_price_q16 = 150.0
    asm.li("t0", 1 << 15)
    asm.sw("t0", "s2", 0x1C)   # spread_thresh = 0.5

    # Tick 1: price = 100.0 (initialize EMA) -> auth_ok=1 (bit2), reset_ema=1 (bit1), tick_valid=1 (bit0) => 0x7
    asm.li("t0", 100 << 16)
    asm.sw("t0", "s2", 0x00)
    asm.li("t0", 0x7)
    asm.sw("t0", "s2", 0x20)
    asm.label("wait_hft1")
    asm.lw("t0", "s2", 0x24)
    asm.andi("t1", "t0", 1)
    asm.beq("t1", "zero", "wait_hft1")

    # Tick 2: price = 108.0 -> BUY approved! (auth_ok=1, tick_valid=1 => 0x5)
    asm.li("t0", 108 << 16)
    asm.sw("t0", "s2", 0x00)
    asm.li("t0", 0x5)
    asm.sw("t0", "s2", 0x20)
    asm.label("wait_hft2")
    asm.lw("t0", "s2", 0x24)
    asm.andi("t1", "t0", 1)
    asm.beq("t1", "zero", "wait_hft2")
    asm.sw("t0", "s4", 0x0C)
    # Check approved bit (bit 1) == 1
    asm.andi("t1", "t0", 2)
    asm.beq("t1", "zero", "fail_hft_buy")

    # Tick 3: price = 999.0 -> Fat-finger collar REJECT!
    asm.li("t0", 999 << 16)
    asm.sw("t0", "s2", 0x00)
    asm.li("t0", 0x5)
    asm.sw("t0", "s2", 0x20)
    asm.label("wait_hft3")
    asm.lw("t0", "s2", 0x24)
    asm.andi("t1", "t0", 1)
    asm.beq("t1", "zero", "wait_hft3")
    asm.sw("t0", "s4", 0x10)
    # Check approved bit (bit 1) == 0 and collar reject (bit 5 = 0x20) == 0x20
    asm.andi("t1", "t0", 2)
    asm.bne("t1", "zero", "fail_hft_collar")
    asm.andi("t1", "t0", 0x20)
    asm.beq("t1", "zero", "fail_hft_collar")

    # Store final BIST signature and cycle count
    asm.lw("t0", "s0", 0x08)
    asm.sw("t0", "s4", 0x14)
    asm.lw("t0", "s0", 0x00)
    asm.sw("t0", "s4", 0x18)

    # PASS: write 0x8000_0000 to halt mailbox
    asm.li("t0", 0x80000000)
    asm.sw("t0", "s3", 0x00)
    asm.label("done_loop")
    asm.jal("zero", "done_loop")

    # Failure handlers with distinct exit codes
    asm.label("fail_ntt_fwd")
    asm.li("t0", 0x80000001)
    asm.sw("t0", "s3", 0x00)
    asm.jal("zero", "done_loop")

    asm.label("fail_ntt_inv")
    asm.li("t0", 0x80000002)
    asm.sw("t0", "s3", 0x00)
    asm.jal("zero", "done_loop")

    asm.label("fail_hft_buy")
    asm.li("t0", 0x80000003)
    asm.sw("t0", "s3", 0x00)
    asm.jal("zero", "done_loop")

    asm.label("fail_hft_collar")
    asm.li("t0", 0x80000004)
    asm.sw("t0", "s3", 0x00)
    asm.jal("zero", "done_loop")

    return asm.build()


def write_hex(words: List[int], out_path: Path, total_words: int = 1024) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    padded = list(words) + [0x00000013] * max(0, total_words - len(words))
    lines = [f"{w:08x}" for w in padded[:total_words]]
    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    firmware = build_trishul_firmware()
    target = Path(__file__).resolve().parent / "trishul_firmware.hex"
    write_hex(firmware, target)
    print(f"Generated {len(firmware)} RV32I instructions -> {target}")
