"""Tests for TRISHUL VCD Waveform Parser and Flask Verification Dashboard."""

from pathlib import Path

from dashboard.server import create_app
from dashboard.vcd_parser import parse_vcd


def test_vcd_parser_minimal(tmp_path: Path) -> None:
    vcd_file = tmp_path / "sample.vcd"
    vcd_file.write_text(
        "$timescale 1ns $end\n"
        "$scope module tb $end\n"
        "$var wire 1 ! clk $end\n"
        "$var wire 4 \" cnt [3:0] $end\n"
        "$upscope $end\n"
        "$enddefinitions $end\n"
        "#0\n0!\nb0000 \"\n"
        "#5\n1!\nb0001 \"\n"
        "#10\n0!\n",
        encoding="utf-8",
    )
    parsed = parse_vcd(vcd_file)
    assert parsed["timescale"] == "1ns"
    assert parsed["end_time"] == 10
    assert len(parsed["signals"]) == 2
    assert parsed["signals"][1]["events"][1]["label"] == "1"


def test_dashboard_routes_and_day1_endpoint() -> None:
    app = create_app()
    client = app.test_client()

    r_home = client.get("/")
    assert r_home.status_code == 200
    assert b"TRISHUL" in r_home.data

    r_ov = client.get("/api/overview")
    assert r_ov.status_code == 200
    ov = r_ov.get_json()
    assert any(d["name"] == "day-001-counter" for d in ov["day_folders"])
    assert any(d["name"] == "day-002-q16-fixed-point" for d in ov["day_folders"])

    r_day1 = client.post("/api/run/day1")
    assert r_day1.status_code == 200
    d1 = r_day1.get_json()
    assert d1["ok"] is True
    assert d1["golden"]["final_count"] == 4
    assert len(d1["rows"]) >= 7
    assert len(d1["vcd"]["signals"]) > 0

    r_day2 = client.post("/api/run/day2")
    assert r_day2.status_code == 200
    d2 = r_day2.get_json()
    assert d2["ok"] is True
    assert d2["gpu_quantization"]["sqnr_rne_db"] > 80.0
    assert len(d2["rows"]) == 11
    assert len(d2["vcd"]["signals"]) > 0

    r_soc = client.post("/api/run/soc")
    assert r_soc.status_code == 200
    soc = r_soc.get_json()
    assert soc["ok"] is True
    assert len(soc["simulations"]) == 3
