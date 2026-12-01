"""Verification tests for the TRISHUL RV32I assembler and firmware image."""

from pathlib import Path

from sw.riscv_programs.gen_trishul_firmware import build_trishul_firmware


def test_firmware_hex_matches_generator() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    hex_path = repo_root / "sw" / "riscv_programs" / "trishul_firmware.hex"
    assert hex_path.exists(), "trishul_firmware.hex is missing"

    words = build_trishul_firmware()
    assert len(words) > 50 and len(words) < 1024

    hex_lines = [ln.strip().lower() for ln in hex_path.read_text(encoding="utf-8").splitlines() if ln.strip()]
    assert len(hex_lines) == 1024
    for idx, word in enumerate(words):
        assert hex_lines[idx] == f"{word:08x}"
