"""
Pure-Python VCD (Value Change Dump) Parser for TRISHUL RTL Waveforms.
Parses `.vcd` output from Icarus Verilog (`iverilog` / `vvp`) into structured
signal metadata and timestamped transitions for browser SVG waveform rendering.
"""

from __future__ import annotations

import re
from pathlib import Path
from typing import Dict, List, Tuple


def parse_vcd(vcd_path: Path, max_events: int = 2000) -> Dict[str, object]:
    """Parse an IEEE 1364 VCD file into signals, timestamps, and per-signal series."""
    text = vcd_path.read_text(encoding="utf-8", errors="replace")
    lines = text.splitlines()

    timescale = "1ps"
    signals_by_sym: Dict[str, Dict[str, object]] = {}
    ordered_syms: List[str] = []
    scope_stack: List[str] = []

    in_defs = True
    current_time = 0
    # Per symbol list of (time, int_or_str_val)
    transitions: Dict[str, List[Tuple[int, str]]] = {}
    times_seen: List[int] = []
    event_count = 0

    i = 0
    n = len(lines)
    while i < n:
        line = lines[i].strip()
        i += 1
        if not line:
            continue

        if in_defs:
            if line.startswith("$timescale"):
                if "$end" in line:
                    m = re.search(r"\$timescale\s+(.+?)\s+\$end", line)
                    if m:
                        timescale = m.group(1).strip()
                else:
                    parts = []
                    while i < n and "$end" not in lines[i]:
                        parts.append(lines[i].strip())
                        i += 1
                    if parts:
                        timescale = " ".join(parts)
            elif line.startswith("$scope"):
                toks = line.split()
                if len(toks) >= 3:
                    scope_stack.append(toks[2])
            elif line.startswith("$upscope"):
                if scope_stack:
                    scope_stack.pop()
            elif line.startswith("$var"):
                # $var wire 8 ! count [7:0] $end
                toks = line.split()
                if len(toks) >= 5:
                    width = int(toks[2])
                    sym = toks[3]
                    name = toks[4]
                    if sym not in signals_by_sym:
                        full_name = f"{scope_stack[-1]}.{name}" if scope_stack else name
                        signals_by_sym[sym] = {
                            "sym": sym,
                            "name": name,
                            "full_name": full_name,
                            "width": width,
                        }
                        ordered_syms.append(sym)
                        transitions[sym] = []
            elif line.startswith("$enddefinitions"):
                in_defs = False
            continue

        # Simulation value-change section
        if line.startswith("$"):
            continue
        if line.startswith("#"):
            current_time = int(line[1:])
            if not times_seen or times_seen[-1] != current_time:
                times_seen.append(current_time)
            continue

        if event_count >= max_events:
            continue

        if line[0] in ("b", "B"):
            parts = line.split()
            if len(parts) == 2:
                bits = parts[0][1:]
                sym = parts[1]
                if sym in transitions:
                    transitions[sym].append((current_time, bits))
                    event_count += 1
        elif line[0] in ("0", "1", "x", "X", "z", "Z"):
            val = line[0].lower()
            sym = line[1:].strip()
            if sym in transitions:
                transitions[sym].append((current_time, val))
                event_count += 1

    end_time = times_seen[-1] if times_seen else 0
    signal_list = []
    for sym in ordered_syms:
        meta = dict(signals_by_sym[sym])
        # Deduplicate redundant consecutive points at same timestamp by keeping latest
        pts = transitions[sym]
        width = int(meta["width"])
        formatted = []
        for t, raw in pts:
            if width > 1 and set(raw) <= {"0", "1"}:
                dec = str(int(raw, 2))
            else:
                dec = raw
            formatted.append({"t": t, "raw": raw, "label": dec})
        meta["events"] = formatted
        signal_list.append(meta)

    return {
        "timescale": timescale,
        "end_time": end_time,
        "signals": signal_list,
    }
