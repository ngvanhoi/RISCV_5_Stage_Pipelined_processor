"""Generate uniform, sharp-cornered RTL/ASIC-datasheet diagrams for Spec & uArch docs.

Visual Rules (Unified across all 9 figures):
- Sharp 90-degree corners everywhere: radius=0.0 on boxes/zones, rad=0.0 on all buses/wires.
- Compact canvas widths (7.0-9.0 in) + large readable fonts (9.5-11.0 pt, bold headers).
- Strict Hardware Semantic Color System (consistent across every figure):
    C_CORE   = #DBEAFE  (CPU Core, Compute, Pipeline Logic, OBI Master)
    C_MEM    = #F1F5F9  (L1 Cache, SRAM, Memory Arrays)
    C_PERIPH = #FEF3C7  (UART, APB3 Peripheral, MMIO)
    C_ALERT  = #FEE2E2  (Stall, Cache Miss / Refill)
    C_WHITE  = #FFFFFF  (Interconnect, Decoder, Bridge, Register Bars, Idle)
"""

from __future__ import annotations

import sys
from pathlib import Path

SKILL_SCRIPTS = Path("/home/hoinguyen/.gemini/antigravity-cli/skills/draw-diagram/scripts")
sys.path.insert(0, str(SKILL_SCRIPTS))

from diagram_style import (
    box_anchor,
    create_diagram_canvas,
    draw_box,
    draw_edge_label,
    draw_group_zone,
    draw_junction_dot,
    rounded_ortho_arrow,
    save_diagram,
    set_theme,
)

OUT_DIR = Path(__file__).resolve().parent

# Unified Hardware Semantic Palette
C_CORE = "#DBEAFE"    # Blue: CPU / Compute
C_MEM = "#F1F5F9"     # Slate: Cache / Memory
C_PERIPH = "#FEF3C7"  # Amber: UART / APB3 MMIO
C_ALERT = "#FEE2E2"   # Coral: Stall / Miss / Refill
C_WHITE = "#FFFFFF"   # White: Interconnect / Idle / Sub-cells
C_PIPE = "#CBD5E1"    # Dark slate: Pipeline register bars


def _init_theme() -> dict[str, str]:
    return set_theme(
        "high_contrast",
        overrides={
            "neutral": C_WHITE,
            "setup": C_MEM,
            "process": C_CORE,
            "wait": C_PERIPH,
            "critical": C_ALERT,
            "output": C_MEM,
            "zone": "#F8FAFC",
            "stroke": "#0F172A",
            "group_edge": "#334155",
        },
    )


def build_soc_architecture() -> None:
    """1. Top-level riscv_soc block diagram (sharp 90-deg RTL schematic)."""
    pal = _init_theme()
    fig, ax = create_diagram_canvas(9.4, 5.2)

    # Sharp dashed subsystem containers
    draw_group_zone(ax, 4.30, 3.60, 3.90, 1.35, "Instruction Memory (Cacheable)", radius=0.0, fontsize=9.2)
    draw_group_zone(ax, 4.30, 1.95, 3.90, 1.35, "Data Memory (Cacheable)", radius=0.0, fontsize=9.2)
    draw_group_zone(ax, 4.30, 0.30, 3.90, 1.35, "MMIO Peripheral (Uncacheable)", radius=0.0, fontsize=9.2)

    # CPU Core
    draw_box(
        ax, 0.25, 1.20, 1.55, 3.25,
        "riscv_core\nRV32I\n5-Stage",
        facecolor=C_CORE, bold=True, radius=0.0, fontsize=10.2,
    )

    # Address Decoder
    dec = draw_box(
        ax, 2.40, 1.20, 1.30, 0.86,
        "dmem_decoder\nAddr Decode",
        facecolor=C_WHITE, bold=True, radius=0.0, fontsize=9.0,
    )

    # Instruction Path (y = 3.74, h = 0.74 -> cy = 4.11)
    ic = draw_box(
        ax, 4.46, 3.74, 1.48, 0.74,
        "l1_icache\n1KB Direct-Map",
        facecolor=C_MEM, bold=True, radius=0.0, fontsize=9.0,
    )
    imem = draw_box(
        ax, 6.56, 3.74, 1.48, 0.74,
        "main_imem\nOBI SRAM",
        facecolor=C_WHITE, bold=True, radius=0.0, fontsize=9.0,
    )

    # Data Cacheable Path (y = 2.09, h = 0.74 -> cy = 2.46)
    dc = draw_box(
        ax, 4.46, 2.09, 1.48, 0.74,
        "l1_dcache\n1KB Write-Thru",
        facecolor=C_MEM, bold=True, radius=0.0, fontsize=9.0,
    )
    dmem = draw_box(
        ax, 6.56, 2.09, 1.48, 0.74,
        "main_dmem\nOBI SRAM",
        facecolor=C_WHITE, bold=True, radius=0.0, fontsize=9.0,
    )

    # MMIO Peripheral Path (y = 0.44, h = 0.74 -> cy = 0.81)
    br = draw_box(
        ax, 4.46, 0.44, 1.48, 0.74,
        "obi2apb_bridge\nOBI to APB3",
        facecolor=C_WHITE, bold=True, radius=0.0, fontsize=8.8,
    )
    uart = draw_box(
        ax, 6.56, 0.44, 1.48, 0.74,
        "uart_apb\nSiFive UART",
        facecolor=C_PERIPH, bold=True, radius=0.0, fontsize=9.0,
    )

    # Sharp External I/O Port Box
    pins = draw_box(
        ax, 8.50, 0.48, 0.72, 0.66,
        "uart_tx\nuart_rx",
        facecolor=C_WHITE, bold=False, radius=0.0, fontsize=8.6,
    )

    # Sharp 90-degree bus connections
    rounded_ortho_arrow(ax, [(1.80, 4.11), box_anchor(ic, "left")], rad=0.0)
    draw_edge_label(ax, 3.05, 4.30, "I-OBI", fontsize=9.0)

    rounded_ortho_arrow(ax, [box_anchor(ic, "right"), box_anchor(imem, "left")], rad=0.0)
    draw_edge_label(ax, 6.25, 4.30, "I-OBI", fontsize=8.6)

    rounded_ortho_arrow(ax, [(1.80, 1.63), box_anchor(dec, "left")], rad=0.0)
    draw_edge_label(ax, 2.10, 1.83, "D-OBI", fontsize=8.6)

    # Decoder fan-out
    jx = 4.00
    ax.plot([3.70, jx], [1.63, 1.63], color=pal["stroke"], lw=1.2, zorder=4)
    rounded_ortho_arrow(ax, [(jx, 1.63), (jx, 2.46), box_anchor(dc, "left")], rad=0.0)
    rounded_ortho_arrow(ax, [(jx, 1.63), (jx, 0.81), box_anchor(br, "left")], rad=0.0)
    draw_junction_dot(ax, jx, 1.63)
    draw_edge_label(ax, 3.38, 2.46, "0x0000_xxxx", fontsize=8.2)
    draw_edge_label(ax, 3.38, 0.81, "0x1000_00xx", fontsize=8.2)

    rounded_ortho_arrow(ax, [box_anchor(dc, "right"), box_anchor(dmem, "left")], rad=0.0)
    draw_edge_label(ax, 6.25, 2.65, "D-OBI", fontsize=8.6)

    rounded_ortho_arrow(ax, [box_anchor(br, "right"), box_anchor(uart, "left")], rad=0.0)
    draw_edge_label(ax, 6.25, 1.00, "APB3", fontsize=8.6)

    rounded_ortho_arrow(ax, [box_anchor(uart, "right"), box_anchor(pins, "left")], rad=0.0, ls="--")

    save_diagram(fig, OUT_DIR / "soc_architecture")


def build_cache_fsm() -> None:
    """2. Unified L1 Cache FSM (I-Cache uses top Read path; D-Cache adds WRITE_MEM)."""
    pal = _init_theme()
    fig, ax = create_diagram_canvas(8.6, 4.4)

    # Dashed group separating D-Cache-only Write-Through branch
    draw_group_zone(ax, 3.05, 0.56, 2.75, 1.38, "D-Cache Only (Write-Through)", radius=0.0, fontsize=8.4)

    s_idle = draw_box(ax, 0.30, 1.80, 1.55, 0.82, "IDLE\ncpu_gnt = 1", facecolor=C_WHITE, bold=True, radius=0.0, fontsize=9.6)
    s_refill = draw_box(ax, 3.30, 2.74, 1.80, 0.82, "REFILL\nFetch 4 Words", facecolor=C_ALERT, bold=True, radius=0.0, fontsize=9.6)
    s_resp = draw_box(ax, 6.45, 2.74, 1.75, 0.82, "RESP\ncpu_rvalid = 1", facecolor=C_CORE, bold=True, radius=0.0, fontsize=9.6)
    s_wmem = draw_box(ax, 3.30, 0.74, 2.25, 0.80, "WRITE_MEM\nWrite-Through OBI", facecolor=C_MEM, bold=True, radius=0.0, fontsize=9.2)

    # Self-loop on IDLE (Read Hit)
    rounded_ortho_arrow(ax, [(0.82, 2.62), (0.82, 3.22), (1.33, 3.22), (1.33, 2.62)], rad=0.0, ls="--")
    draw_edge_label(ax, 1.07, 3.50, "Read Hit\n(1-cyc rvalid)", fontsize=8.6)

    # Sharp T-junction fan-out
    jx = 2.25
    ax.plot([1.85, jx], [2.21, 2.21], color=pal["stroke"], lw=1.2, zorder=4)
    rounded_ortho_arrow(ax, [(jx, 2.21), (jx, 3.15), box_anchor(s_refill, "left")], rad=0.0)
    rounded_ortho_arrow(ax, [(jx, 2.21), (jx, 1.14), box_anchor(s_wmem, "left")], rad=0.0)
    draw_junction_dot(ax, jx, 2.21)
    draw_edge_label(ax, 2.76, 3.36, "Read Miss", fontsize=8.6)
    draw_edge_label(ax, 2.62, 0.82, "Write\nHit/Miss", fontsize=8.2)

    # Self-loop on REFILL
    rounded_ortho_arrow(ax, [(3.92, 3.56), (3.92, 4.02), (4.48, 4.02), (4.48, 3.56)], rad=0.0, ls="--")
    draw_edge_label(ax, 4.20, 4.20, "word_cnt < 3", fontsize=8.6)

    # REFILL -> RESP
    rounded_ortho_arrow(ax, [box_anchor(s_refill, "right"), box_anchor(s_resp, "left")], rad=0.0)
    draw_edge_label(ax, 5.77, 3.38, "last rvalid", fontsize=8.6)

    # Return rail along bottom
    rounded_ortho_arrow(ax, [box_anchor(s_resp, "bottom"), (7.325, 0.24), (1.075, 0.24), box_anchor(s_idle, "bottom")], rad=0.0, ls="--")
    draw_edge_label(ax, 7.325, 1.50, "Return word", fontsize=8.6)

    ax.plot([4.425, 4.425], [0.74, 0.24], color=pal["group_edge"], lw=1.2, ls="--", zorder=4)
    draw_junction_dot(ax, 4.425, 0.24, color=pal["group_edge"])
    draw_edge_label(ax, 5.85, 0.44, "mem_rvalid -> rvalid=1", fontsize=8.2)

    save_diagram(fig, OUT_DIR / "cache_fsm")


def build_memory_map() -> None:
    """4. Harvard System Memory Map (sharp rectangular address spaces)."""
    pal = _init_theme()
    fig, ax = create_diagram_canvas(8.0, 4.8)

    ax.text(2.15, 4.50, "Instruction Space (I-OBI)", ha="center", va="center", fontsize=10.5, fontweight="bold", color=pal["stroke"])
    ax.text(5.85, 4.50, "Data Space (D-OBI)", ha="center", va="center", fontsize=10.5, fontweight="bold", color=pal["stroke"])

    # Left: Instruction Space
    draw_box(ax, 1.00, 0.35, 2.30, 0.85, "Main IMEM (4 KB)\n0x0000_0000 - 0x0000_0FFF", facecolor=C_MEM, bold=True, radius=0.0, fontsize=8.8)
    draw_box(ax, 1.00, 1.20, 2.30, 0.80, "Unimplemented (60 KB)\n0x0000_1000 - 0x0000_FFFF", facecolor=C_WHITE, bold=False, radius=0.0, fontsize=8.4)
    draw_box(ax, 1.00, 2.00, 2.30, 2.20, "Reserved\n0x0001_0000 - 0xFFFF_FFFF", facecolor=C_WHITE, bold=False, radius=0.0, fontsize=8.6)

    # Right: Data Space
    draw_box(ax, 4.70, 0.35, 2.30, 0.85, "Main DMEM (4 KB)\n0x0000_0000 - 0x0000_0FFF", facecolor=C_MEM, bold=True, radius=0.0, fontsize=8.8)
    draw_box(ax, 4.70, 1.20, 2.30, 0.80, "Unimplemented (60 KB)\n0x0000_1000 - 0x0000_FFFF", facecolor=C_WHITE, bold=False, radius=0.0, fontsize=8.4)
    draw_box(ax, 4.70, 2.00, 2.30, 0.65, "Reserved", facecolor=C_WHITE, bold=False, radius=0.0, fontsize=8.6)
    draw_box(ax, 4.70, 2.65, 2.30, 0.90, "UART MMIO (256 B)\n0x1000_0000 - 0x1000_00FF\nUncacheable (APB3)", facecolor=C_PERIPH, bold=True, radius=0.0, fontsize=8.6)
    draw_box(ax, 4.70, 3.55, 2.30, 0.65, "Reserved", facecolor=C_WHITE, bold=False, radius=0.0, fontsize=8.6)

    # Side labels
    ax.text(0.86, 0.77, "Cacheable\n(I-Cache)", ha="right", va="center", fontsize=8.6, color=pal["group_edge"])
    ax.text(7.14, 0.77, "Cacheable\n(D-Cache)", ha="left", va="center", fontsize=8.6, color=pal["group_edge"])
    ax.text(7.14, 3.10, "Bypass\nD-Cache", ha="left", va="center", fontsize=8.6, color=pal["group_edge"])

    save_diagram(fig, OUT_DIR / "memory_map")


def _draw_wave(ax, x0: float, y0: float, cw: float, h: float, levels: list[int], color: str) -> None:
    """Draw a clean 1-bit digital timing waveform across cycle slots."""
    xs, ys = [], []
    for i, lv in enumerate(levels):
        x_start = x0 + i * cw
        x_end = x_start + cw
        y_val = y0 + (h if lv else 0.0)
        if xs and ys[-1] != y_val:
            xs.append(x_start)
            ys.append(y_val)
        xs.extend([x_start, x_end])
        ys.extend([y_val, y_val])
    ax.plot(xs, ys, color=color, lw=1.35, zorder=4)


def _draw_clk_wave(ax, x0: float, y0: float, cw: float, h: float, n_cycles: int, color: str) -> None:
    """Draw a crisp square clock waveform with rising edges at each cycle start."""
    xs, ys = [], []
    for i in range(n_cycles):
        x_s = x0 + i * cw
        x_m = x_s + 0.5 * cw
        x_e = x_s + cw
        xs.extend([x_s, x_s, x_m, x_m, x_e])
        ys.extend([y0, y0 + h, y0 + h, y0, y0])
    ax.plot(xs, ys, color=color, lw=1.2, zorder=4)


def build_obi_apb_timing() -> None:
    """5. Bus Timing Waveform: OBI v1.2 (1-cyc Hit vs Miss) & AMBA APB3 (Setup->Access)."""
    pal = _init_theme()
    fig, ax = create_diagram_canvas(9.4, 4.5)

    # --- Panel A (Left): OBI v1.2 Timing (5 cycles) ---
    draw_group_zone(ax, 0.20, 0.25, 4.65, 4.00, "A. OBI v1.2: 1-Cycle Hit (T1) & Miss Stall (T2-T4)", radius=0.0, fontsize=8.8)
    x0_a, cw_a, n_a = 1.15, 0.70, 5
    # Vertical cycle gridlines
    for i in range(n_a + 1):
        gx = x0_a + i * cw_a
        ax.plot([gx, gx], [1.05, 3.60], color="#CBD5E1", lw=0.8, ls=":", zorder=2)
    for i in range(n_a):
        ax.text(x0_a + (i + 0.5) * cw_a, 3.74, f"T{i+1}", ha="center", va="center", fontsize=8.4, fontweight="bold", color=pal["group_edge"])

    rows_a = [
        (3.22, "clk", None),
        (2.58, "req", [1, 1, 0, 0, 0]),
        (1.94, "gnt", [1, 1, 0, 0, 1]),
        (1.30, "rvalid", [0, 1, 0, 0, 1]),
    ]
    for ry, lbl, lv in rows_a:
        ax.text(1.02, ry + 0.14, lbl, ha="right", va="center", fontsize=8.6, fontweight="bold")
        if lv is None:
            _draw_clk_wave(ax, x0_a, ry, cw_a, 0.28, n_a, pal["stroke"])
        else:
            _draw_wave(ax, x0_a, ry, cw_a, 0.28, lv, pal["stroke"])

    # Data bus row for rdata
    ax.text(1.02, 0.78, "rdata", ha="right", va="center", fontsize=8.6, fontweight="bold")
    draw_box(ax, x0_a + 1 * cw_a, 0.60, cw_a, 0.34, "Hit D0", facecolor=C_CORE, bold=True, radius=0.0, fontsize=8.0)
    draw_box(ax, x0_a + 2 * cw_a, 0.60, 2 * cw_a, 0.34, "Cache Refill (Stall)", facecolor=C_ALERT, bold=True, radius=0.0, fontsize=7.8)
    draw_box(ax, x0_a + 4 * cw_a, 0.60, cw_a, 0.34, "Miss D1", facecolor=C_CORE, bold=True, radius=0.0, fontsize=8.0)

    # --- Panel B (Right): AMBA APB3 Transfer (4 cycles) ---
    draw_group_zone(ax, 5.05, 0.25, 4.15, 4.00, "B. AMBA APB3: Setup -> Access (0 Wait-State)", radius=0.0, fontsize=8.8)
    x0_b, cw_b, n_b = 6.05, 0.72, 4
    for i in range(n_b + 1):
        gx = x0_b + i * cw_b
        ax.plot([gx, gx], [1.05, 3.60], color="#CBD5E1", lw=0.8, ls=":", zorder=2)
    phase_lbls = ["IDLE", "SETUP", "ACCESS", "IDLE"]
    for i, pl in enumerate(phase_lbls):
        ax.text(x0_b + (i + 0.5) * cw_b, 3.74, pl, ha="center", va="center", fontsize=8.0, fontweight="bold", color=pal["group_edge"])

    rows_b = [
        (3.22, "clk", None),
        (2.58, "psel", [0, 1, 1, 0]),
        (1.94, "penable", [0, 0, 1, 0]),
        (1.30, "pready", [1, 1, 1, 1]),
    ]
    for ry, lbl, lv in rows_b:
        ax.text(5.92, ry + 0.14, lbl, ha="right", va="center", fontsize=8.6, fontweight="bold")
        if lv is None:
            _draw_clk_wave(ax, x0_b, ry, cw_b, 0.28, n_b, pal["stroke"])
        else:
            _draw_wave(ax, x0_b, ry, cw_b, 0.28, lv, pal["stroke"])

    ax.text(5.92, 0.78, "paddr/data", ha="right", va="center", fontsize=8.2, fontweight="bold")
    draw_box(ax, x0_b + 1 * cw_b, 0.60, 2 * cw_b, 0.34, "Valid Addr / WData / RData", facecolor=C_PERIPH, bold=True, radius=0.0, fontsize=7.8)

    save_diagram(fig, OUT_DIR / "obi_apb_timing")


def build_pipeline_datapath() -> None:
    """6. 5-Stage RV32I Pipeline Datapath (sharp RTL blocks & uniform palette)."""
    pal = _init_theme()
    fig, ax = create_diagram_canvas(9.6, 5.0)

    # Stage headers (uniform C_CORE for compute stages, C_MEM for MEM)
    stage_x = [0.25, 2.15, 4.05, 5.95, 7.85]
    stage_w = 1.50
    stage_headers = [
        ("IF: Fetch", C_CORE),
        ("ID: Decode", C_CORE),
        ("EX: Execute", C_CORE),
        ("MEM: Memory", C_MEM),
        ("WB: Writeback", C_CORE),
    ]
    for x, (title, fc) in zip(stage_x, stage_headers):
        draw_box(ax, x, 4.35, stage_w, 0.44, title, facecolor=fc, bold=True, radius=0.0, fontsize=9.2)

    # Sharp Pipeline Register vertical bars
    pipe_labels = ["IF/ID", "ID/EX", "EX/MEM", "MEM/WB"]
    pipe_x = [1.88, 3.78, 5.68, 7.58]
    for px, plbl in zip(pipe_x, pipe_labels):
        draw_box(ax, px, 1.75, 0.14, 2.30, "", facecolor=C_PIPE, radius=0.0, lw=1.0)
        ax.text(px + 0.07, 4.10, plbl, ha="center", va="bottom", fontsize=7.8, fontweight="bold", color=pal["group_edge"])

    # Stage blocks (clean white internals, tinted only where role differs)
    b_pc = draw_box(ax, 0.30, 3.22, 1.40, 0.68, "PC Reg\n+4 / Target", facecolor=C_WHITE, bold=True, radius=0.0, fontsize=8.8)
    b_iobi = draw_box(ax, 0.30, 1.98, 1.40, 0.80, "I-OBI Fetch\nSkid & Kill", facecolor=C_MEM, bold=True, radius=0.0, fontsize=8.8)

    b_ctrl = draw_box(ax, 2.20, 3.22, 1.40, 0.68, "Controller\n& ImmGen", facecolor=C_WHITE, bold=True, radius=0.0, fontsize=8.8)
    b_rf = draw_box(ax, 2.20, 1.98, 1.40, 0.80, "Reg File\n32x32 Bypass", facecolor=C_WHITE, bold=True, radius=0.0, fontsize=8.6)

    b_fwd = draw_box(ax, 4.10, 3.22, 1.40, 0.68, "Forwarding\n& ALU Mux", facecolor=C_WHITE, bold=True, radius=0.0, fontsize=8.8)
    b_alu = draw_box(ax, 4.10, 1.98, 1.40, 0.80, "ALU & Branch\nTarget / JALR", facecolor=C_CORE, bold=True, radius=0.0, fontsize=8.6)

    b_dobi = draw_box(ax, 6.00, 2.42, 1.40, 1.00, "D-OBI Master\nLoad / Store\nByte Align", facecolor=C_MEM, bold=True, radius=0.0, fontsize=8.6)
    b_wb = draw_box(ax, 7.90, 2.42, 1.40, 1.00, "Load Ext &\nWB Mux\nALU/Mem/PC+4", facecolor=C_WHITE, bold=True, radius=0.0, fontsize=8.4)

    # Sharp 90-degree datapath arrows
    rounded_ortho_arrow(ax, [box_anchor(b_pc, "bottom"), box_anchor(b_iobi, "top")], rad=0.0)
    rounded_ortho_arrow(ax, [box_anchor(b_iobi, "right"), (1.88, 2.38)], rad=0.0)
    rounded_ortho_arrow(ax, [(2.02, 2.38), box_anchor(b_rf, "left")], rad=0.0)
    rounded_ortho_arrow(ax, [(2.02, 3.56), box_anchor(b_ctrl, "left")], rad=0.0)
    rounded_ortho_arrow(ax, [box_anchor(b_ctrl, "right"), (3.78, 3.56)], rad=0.0)
    rounded_ortho_arrow(ax, [(3.92, 3.56), box_anchor(b_fwd, "left")], rad=0.0)
    rounded_ortho_arrow(ax, [box_anchor(b_rf, "right"), (3.78, 2.38)], rad=0.0)
    rounded_ortho_arrow(ax, [(3.92, 2.38), box_anchor(b_alu, "left")], rad=0.0)
    rounded_ortho_arrow(ax, [box_anchor(b_fwd, "bottom"), box_anchor(b_alu, "top")], rad=0.0)
    rounded_ortho_arrow(ax, [box_anchor(b_alu, "right"), (5.68, 2.38)], rad=0.0)
    rounded_ortho_arrow(ax, [(5.82, 2.92), box_anchor(b_dobi, "left")], rad=0.0)
    rounded_ortho_arrow(ax, [box_anchor(b_dobi, "right"), (7.58, 2.92)], rad=0.0)
    rounded_ortho_arrow(ax, [(7.72, 2.92), box_anchor(b_wb, "left")], rad=0.0)

    # 3 Bottom Feedback Rails (sharp 90-deg)
    rounded_ortho_arrow(ax, [box_anchor(b_dobi, "bottom"), (6.70, 1.32), (4.80, 1.32), box_anchor(b_alu, "bottom")], rad=0.0, ls="--")
    draw_edge_label(ax, 5.75, 1.32, "MEM -> EX Forward", fontsize=8.4)

    rounded_ortho_arrow(ax, [box_anchor(b_wb, "bottom"), (8.60, 0.84), (2.90, 0.84), box_anchor(b_rf, "bottom")], rad=0.0, ls="-")
    draw_edge_label(ax, 5.75, 0.84, "Writeback (RdW, ResultW) & WB -> EX Forward", fontsize=8.4)

    rounded_ortho_arrow(ax, [(4.45, 1.98), (4.45, 0.36), (1.00, 0.36), box_anchor(b_iobi, "bottom")], rad=0.0, ls="--")
    draw_edge_label(ax, 2.72, 0.36, "Branch / JAL / JALR Target & Flush (PCSrcE)", fontsize=8.4)

    save_diagram(fig, OUT_DIR / "pipeline_datapath")


def build_pipeline_hazards() -> None:
    """7. 2-Panel Hazard Timing Diagram (sharp boxes, readable labels)."""
    pal = _init_theme()
    fig, ax = create_diagram_canvas(9.4, 4.1)

    # Panel A
    draw_group_zone(ax, 0.20, 0.30, 4.30, 3.55, "A. Data Hazard: Forwarding (0-Cycle Penalty)", radius=0.0, fontsize=9.0)
    cycles_a = ["C1", "C2", "C3", "C4", "C5", "C6"]
    cw, ch = 0.50, 0.44
    x0_a = 1.12
    for i, c in enumerate(cycles_a):
        ax.text(x0_a + i * (cw + 0.05) + 0.5 * cw, 3.22, c, ha="center", va="center", fontsize=8.6, fontweight="bold", color=pal["group_edge"])

    ax.text(0.32, 2.66, "ADD x1", ha="left", va="center", fontsize=8.6, fontweight="bold")
    ax.text(0.32, 1.40, "SUB x2,x1", ha="left", va="center", fontsize=8.2, fontweight="bold")

    stages = ["IF", "ID", "EX", "MEM", "WB"]
    for i, st in enumerate(stages):
        fc = C_CORE if st == "EX" else C_WHITE
        draw_box(ax, x0_a + i * (cw + 0.05), 2.44, cw, ch, st, facecolor=fc, bold=(st == "EX"), radius=0.0, fontsize=8.4)
    for i, st in enumerate(stages):
        fc = C_CORE if st == "EX" else C_WHITE
        draw_box(ax, x0_a + (i + 1) * (cw + 0.05), 1.18, cw, ch, st, facecolor=fc, bold=(st == "EX"), radius=0.0, fontsize=8.4)

    ex1_x = x0_a + 2 * (cw + 0.05) + 0.5 * cw
    ex2_x = x0_a + 3 * (cw + 0.05) + 0.5 * cw
    rounded_ortho_arrow(ax, [(ex1_x, 2.44), (ex1_x, 2.04), (ex2_x, 2.04), (ex2_x, 1.62)], rad=0.0)
    draw_edge_label(ax, 2.55, 0.72, "Forward ALU result (EX/MEM -> EX)", fontsize=8.4)

    # Panel B
    draw_group_zone(ax, 4.70, 0.30, 4.50, 3.55, "B. Load-Use Hazard: 1-Cycle Stall + Forward", radius=0.0, fontsize=9.0)
    cycles_b = ["C1", "C2", "C3", "C4", "C5", "C6", "C7"]
    x0_b = 5.62
    cw_b = 0.45
    for i, c in enumerate(cycles_b):
        ax.text(x0_b + i * (cw_b + 0.05) + 0.5 * cw_b, 3.22, c, ha="center", va="center", fontsize=8.6, fontweight="bold", color=pal["group_edge"])

    ax.text(4.82, 2.66, "LW x1", ha="left", va="center", fontsize=8.6, fontweight="bold")
    ax.text(4.82, 1.40, "ADD x2,x1", ha="left", va="center", fontsize=8.2, fontweight="bold")

    for i, st in enumerate(stages):
        fc = C_MEM if st == "MEM" else C_WHITE
        draw_box(ax, x0_b + i * (cw_b + 0.05), 2.44, cw_b, ch, st, facecolor=fc, bold=(st == "MEM"), radius=0.0, fontsize=8.2)

    add_slots = [
        (1, "IF", C_WHITE, False),
        (2, "ID", C_WHITE, False),
        (3, "STALL", C_ALERT, True),
        (4, "EX", C_CORE, True),
        (5, "MEM", C_WHITE, False),
        (6, "WB", C_WHITE, False),
    ]
    for col, st, fc, bld in add_slots:
        draw_box(ax, x0_b + col * (cw_b + 0.05), 1.18, cw_b, ch, st, facecolor=fc, bold=bld, radius=0.0, fontsize=7.6 if st == "STALL" else 8.2)

    mem_x = x0_b + 3 * (cw_b + 0.05) + 0.5 * cw_b
    ex_b_x = x0_b + 4 * (cw_b + 0.05) + 0.5 * cw_b
    rounded_ortho_arrow(ax, [(mem_x, 2.44), (mem_x, 2.04), (ex_b_x, 2.04), (ex_b_x, 1.62)], rad=0.0)
    draw_edge_label(ax, 7.15, 0.72, "1-cyc Stall + Forward LoadData (WB -> EX)", fontsize=8.4)

    save_diagram(fig, OUT_DIR / "pipeline_hazards")


def build_cache_structure() -> None:
    """8. Direct-Mapped 1KB L1 Cache Structure (sharp cells, uniform memory palette)."""
    pal = _init_theme()
    fig, ax = create_diagram_canvas(8.4, 4.6)

    ax.text(4.20, 4.34, "32-bit Address Breakdown (1 KB Direct-Mapped Cache)", ha="center", va="center", fontsize=10.0, fontweight="bold")
    draw_box(ax, 0.65, 3.60, 3.45, 0.52, "Tag [31:10]  (22 bits)", facecolor=C_CORE, bold=True, radius=0.0, fontsize=9.0)
    draw_box(ax, 4.10, 3.60, 1.65, 0.52, "Index [9:4] (6b)", facecolor=C_PERIPH, bold=True, radius=0.0, fontsize=9.0)
    draw_box(ax, 5.75, 3.60, 1.15, 0.52, "Word [3:2]", facecolor=C_MEM, bold=True, radius=0.0, fontsize=8.8)
    draw_box(ax, 6.90, 3.60, 0.95, 0.52, "Byte [1:0]", facecolor=C_WHITE, bold=False, radius=0.0, fontsize=8.4)

    cols = [
        (0.40, 0.65, "Index"),
        (1.12, 0.68, "Valid"),
        (1.88, 1.50, "Tag (22b)"),
        (3.46, 1.05, "Word 0"),
        (4.59, 1.05, "Word 1"),
        (5.72, 1.05, "Word 2"),
        (6.85, 1.05, "Word 3"),
    ]
    for cx, cw, title in cols:
        ax.text(cx + 0.5 * cw, 3.04, title, ha="center", va="center", fontsize=9.0, fontweight="bold", color=pal["stroke"])

    row_specs = [
        (2.44, "0", False),
        (1.98, "1", False),
        (1.52, "2", True),
        (0.88, "62", False),
        (0.42, "63", False),
    ]
    rh = 0.38
    for ry, idx_txt, hi in row_specs:
        ax.text(0.72, ry + 0.5 * rh, idx_txt, ha="center", va="center", fontsize=8.8, fontweight="bold" if hi else "normal")
        v_fc = C_PERIPH if hi else C_WHITE
        t_fc = C_CORE if hi else C_WHITE
        w_fc = C_MEM if hi else C_WHITE
        draw_box(ax, 1.12, ry, 0.68, rh, "1b", facecolor=v_fc, radius=0.0, fontsize=8.6)
        draw_box(ax, 1.88, ry, 1.50, rh, "22 bits", facecolor=t_fc, radius=0.0, fontsize=8.6)
        for wx in (3.46, 4.59, 5.72, 6.85):
            draw_box(ax, wx, ry, 1.05, rh, "32b", facecolor=w_fc, radius=0.0, fontsize=8.6)

    for cx, cw, _ in cols:
        ax.text(cx + 0.5 * cw, 1.38, "...", ha="center", va="center", fontsize=11.0, color=pal["group_edge"])

    ax.text(5.65, 0.16, "128 bits (4 words = 16 B) / line   |   64 lines = 1 KB",
            ha="center", va="center", fontsize=8.8, color=pal["group_edge"])

    save_diagram(fig, OUT_DIR / "cache_structure")


def build_uart_architecture() -> None:
    """9. Internal Block Diagram of uart_apb (sharp RTL blocks, peripheral amber)."""
    _init_theme()
    fig, ax = create_diagram_canvas(8.8, 4.4)

    draw_group_zone(ax, 1.35, 0.25, 6.15, 3.90, "uart_apb  (SiFive UART — AMBA APB3 Slave)", radius=0.0, fontsize=9.4)

    b_apb = draw_box(ax, 0.20, 1.68, 0.90, 0.86, "APB3\nBus", facecolor=C_WHITE, bold=True, radius=0.0, fontsize=9.2)
    b_reg = draw_box(ax, 1.55, 1.15, 1.45, 1.92, "APB3 Regs\ntxdata, rxdata\ntxctrl, rxctrl\ndiv", facecolor=C_PERIPH, bold=True, radius=0.0, fontsize=8.8)

    b_txfsm = draw_box(ax, 3.95, 2.86, 1.50, 0.72, "TX FSM\n8N1 / 8N2", facecolor=C_CORE, bold=True, radius=0.0, fontsize=9.0)
    b_baud = draw_box(ax, 3.95, 1.75, 1.50, 0.72, "Baud Gen\nf_clk/(div+1)", facecolor=C_WHITE, bold=True, radius=0.0, fontsize=8.8)
    b_rxfsm = draw_box(ax, 3.95, 0.62, 1.50, 0.72, "RX FSM\nMid-Bit Sample", facecolor=C_CORE, bold=True, radius=0.0, fontsize=8.8)
    b_sync = draw_box(ax, 6.00, 0.62, 1.30, 0.72, "2-FF Sync\nCDC Safe", facecolor=C_MEM, bold=True, radius=0.0, fontsize=8.8)

    # Sharp external port boxes
    p_tx = draw_box(ax, 7.80, 2.92, 0.80, 0.60, "uart_tx", facecolor=C_WHITE, bold=True, radius=0.0, fontsize=8.8)
    p_rx = draw_box(ax, 7.80, 0.68, 0.80, 0.60, "uart_rx", facecolor=C_WHITE, bold=True, radius=0.0, fontsize=8.8)

    # Sharp 90-degree connections
    rounded_ortho_arrow(ax, [box_anchor(b_apb, "right"), box_anchor(b_reg, "left")], rad=0.0)

    rounded_ortho_arrow(ax, [(3.00, 2.75), (3.48, 2.75), (3.48, 3.22), box_anchor(b_txfsm, "left")], rad=0.0)
    draw_edge_label(ax, 3.48, 3.48, "tx_data", fontsize=8.4)

    rounded_ortho_arrow(ax, [box_anchor(b_reg, "right"), box_anchor(b_baud, "left")], rad=0.0)
    draw_edge_label(ax, 3.48, 2.30, "div[15:0]", fontsize=8.2)

    rounded_ortho_arrow(ax, [box_anchor(b_rxfsm, "left"), (3.48, 0.98), (3.48, 1.48), (3.00, 1.48)], rad=0.0)
    draw_edge_label(ax, 3.48, 0.72, "rx_data", fontsize=8.4)

    rounded_ortho_arrow(ax, [box_anchor(b_baud, "top"), box_anchor(b_txfsm, "bottom")], rad=0.0, ls="--")
    rounded_ortho_arrow(ax, [box_anchor(b_baud, "bottom"), box_anchor(b_rxfsm, "top")], rad=0.0, ls="--")
    draw_edge_label(ax, 5.32, 2.66, "baud_tick", fontsize=8.2)
    draw_edge_label(ax, 5.32, 1.54, "baud_tick", fontsize=8.2)

    rounded_ortho_arrow(ax, [box_anchor(b_txfsm, "right"), box_anchor(p_tx, "left")], rad=0.0)
    rounded_ortho_arrow(ax, [box_anchor(p_rx, "left"), box_anchor(b_sync, "right")], rad=0.0, ls="--")
    rounded_ortho_arrow(ax, [box_anchor(b_sync, "left"), box_anchor(b_rxfsm, "right")], rad=0.0)

    save_diagram(fig, OUT_DIR / "uart_architecture")


if __name__ == "__main__":
    build_soc_architecture()
    build_cache_fsm()
    build_memory_map()
    build_obi_apb_timing()
    build_pipeline_datapath()
    build_pipeline_hazards()
    build_cache_structure()
    build_uart_architecture()
    print("Generated all 8 clean RTL datasheet diagrams in", OUT_DIR)
