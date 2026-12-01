"""
TRISHUL Daily Milestone Scaffolder
Creates `day-by-day/day-XXX-<slug>/` with README, RTL, and testbench templates
so every day's engineering artifact is reproducible and ready to verify & push.
"""

from __future__ import annotations

import argparse
import re
from datetime import date
from pathlib import Path


def next_day_number(day_dir: Path) -> int:
    existing = []
    if day_dir.exists():
        for p in day_dir.iterdir():
            m = re.match(r"day-(\d{3})-", p.name)
            if m:
                existing.append(int(m.group(1)))
    return (max(existing) + 1) if existing else 1


def main() -> None:
    parser = argparse.ArgumentParser(description="Scaffold a new TRISHUL day-by-day folder.")
    parser.add_argument("slug", help="Short lowercase slug, e.g. 'barrett-pipelined' or 'riscv-spi'")
    parser.add_argument("--title", default="", help="Human-readable milestone title")
    parser.add_argument("--day", type=int, default=0, help="Explicit day number (auto-increments if omitted)")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    day_root = repo_root / "day-by-day"
    day_num = args.day if args.day > 0 else next_day_number(day_root)
    slug = re.sub(r"[^a-z0-9-]+", "-", args.slug.lower()).strip("-")
    title = args.title or slug.replace("-", " ").title()

    target = day_root / f"day-{day_num:03d}-{slug}"
    target.mkdir(parents=True, exist_ok=True)

    readme = target / "README.md"
    if not readme.exists():
        readme.write_text(
            f"# TRISHUL — Day {day_num:03d}\n"
            f"## {title}\n\n"
            f"- **Date:** {date.today().isoformat()}\n"
            f"- **Domains:** RISC-V / Cybersecurity PQC / HFT Quant / GPU CUDA / FPGA-ASIC\n\n"
            f"### Objective\n\n"
            f"Describe today's hardware/GPU/quant milestone.\n\n"
            f"### Verification & Metrics\n\n"
            f"- [ ] Icarus Verilog (`iverilog -g2012`) simulation PASS\n"
            f"- [ ] Pytest golden-model & GPU parity PASS\n"
            f"- [ ] Committed & pushed to GitHub\n",
            encoding="utf-8",
        )
    print(f"Scaffolded {target}")


if __name__ == "__main__":
    main()
