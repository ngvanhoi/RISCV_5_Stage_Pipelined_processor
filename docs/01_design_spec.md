# Design Specification: RV32I Pipelined SoC

**Target:** Synthesizable Verilog-2001 (Verilator / Icarus Verilog / Yosys / Vivado / OpenLane)

---

## 1. Tiêu chuẩn tham chiếu & Phạm vi (Standards & Delta)

Hệ thống gồm **CPU RV32I 5 tầng pipeline**, **L1 I/D-Cache**, **Main IMEM/DMEM** (Harvard) và **UART**, tuân thủ các chuẩn sau (chỉ nêu phần thu gọn so với chuẩn gốc):

| Khối | Chuẩn tham chiếu | Phạm vi / Thu gọn (Delta) |
| :--- | :--- | :--- |
| **CPU ISA** | **RISC-V Unprivileged Spec v2.1** | Hỗ trợ **37/40 lệnh RV32I** (bỏ `FENCE`, `ECALL`, `EBREAK`). Không hỗ trợ CSR, Trap/Interrupt, Misaligned Access và các extension M/A/F/D/C. |
| **Core / Cache Bus** | **OBI v1.2** (OpenHW Group) | Tập con **single-outstanding**, `err = 0`. Dùng cho cả I-OBI (read-only) và D-OBI (read/write, byte-enable `be[3:0]`). |
| **Peripheral Bus** | **AMBA APB3** (ARM IHI 0024C) | Kết nối qua OBI-to-APB3 Bridge; Slave đáp ứng 0 wait-state (`pready = 1`, `pslverr = 0`). |
| **UART** | **SiFive FE310 UART** & **RS-232** | Tập con **polling** (bỏ FIFO, bỏ Interrupt `ie`/`ip`), hỗ trợ khung **8N1 / 8N2**, full-duplex. |

---

## 2. Giao diện Top-Level (`riscv_soc`)

- **Clock & Reset:** `clk` (single domain, cạnh lên), `rst_n` (reset đồng bộ mức thấp).
- **External I/O:** `uart_tx` (Output, reset = `1`), `uart_rx` (Input).
- **Reset State:** `PC = 32'h0000_0000`, pipeline = `NOP`, Register File `x0`–`x31` = `0`, toàn bộ `Valid` bit của I/D-Cache = `0`.
- **Illegal Instruction:** Giải mã an toàn thành `NOP` (`RegWrite=0`, `MemWrite=0`, `Branch=0`, `Jump=0`), **không sinh giá trị `X`**.
- **Lưu ý ISA dễ sai:** `x0` luôn bằng `0`; `JALR` bắt buộc xóa bit 0 (`(rs1 + imm) & ~32'd1`); lệnh dịch chỉ dùng 5 bit thấp (`[4:0]`).

---

## 3. Bản đồ bộ nhớ (System Memory Map)

![System Memory Map](figures/memory_map.png)

| Bus | Dải địa chỉ | Thuộc tính | Đích kết nối |
| :--- | :--- | :--- | :--- |
| **Instruction (I-OBI)** | `0x0000_0000` – `0x0000_FFFF` | Cacheable, Read-Only | `L1 I-Cache` -> `Main IMEM` (mặc định 4 KB) |
| **Data (D-OBI)** | `0x0000_0000` – `0x0000_FFFF` | Cacheable, Read/Write | `L1 D-Cache` -> `Main DMEM` (mặc định 4 KB) |
| **MMIO (APB3)** | `0x1000_0000` – `0x1000_00FF` | **Uncacheable** (Bypass D-Cache) | `OBI-to-APB3 Bridge` -> `UART` |

*Quy ước căn lề:* `LW/SW` chia hết cho 4, `LH/LHU/SH` chia hết cho 2, `LB/LBU/SB` mọi địa chỉ byte (Little-Endian).

---

## 4. Đặc tả L1 Cache & Backing Memory

- **Tổ chức (tham số hóa):** Direct-Mapped, mặc định **1 KB** (64 lines × 16 bytes = 4 words/line).
  - Phân rã địa chỉ: `Tag[31:10]` (22b) | `Index[9:4]` (6b) | `WordOffset[3:2]` (2b) | `ByteOffset[1:0]` (2b).
- **L1 I-Cache:** Read Hit = 1 chu kỳ; Read Miss = nạp 4 words từ `Main IMEM`.
- **L1 D-Cache (Write-Through, No-Write-Allocate):**
  - Read Hit = 1 chu kỳ; Read Miss = nạp 4 words từ `Main DMEM`.
  - Write Hit = cập nhật byte (`be[3:0]`) vào D-Cache **và** ghi xuống `Main DMEM`.
  - Write Miss = không nạp line, ghi thẳng xuống `Main DMEM`.
- **Backing Memory (`Main IMEM` / `Main DMEM`):** Chuẩn OBI, có tham số `MEM_LATENCY` (mặc định 4 chu kỳ) để mô phỏng độ trễ thực tế.

---

## 5. Bản đồ thanh ghi UART (Base: `0x1000_0000`, chuẩn SiFive)

| Offset | Tên | Quyền | Reset | Bitfield |
| :---: | :--- | :---: | :---: | :--- |
| `0x00` | `txdata` | R/W | `0x0000_0000` | `[7:0] data` (W): byte phát (ghi khi `full==0 && txen==1`; đọc về `0`).<br>`[31] full` (R): `1` = TX bận, `0` = sẵn sàng. |
| `0x04` | `rxdata` | R | `0x8000_0000` | `[7:0] data` (R): byte thu được. **Đọc khi `empty==0` sẽ xóa dữ liệu (`empty <= 1`)**.<br>`[31] empty` (R): `1` = trống, `0` = có dữ liệu mới. |
| `0x08` | `txctrl` | R/W | `0x0000_0000` | `[0] txen` (bật TX), `[1] nstop` (`0` = 8N1, `1` = 8N2). |
| `0x0C` | `rxctrl` | R/W | `0x0000_0000` | `[0] rxen` (bật RX). |
| `0x10` | `ie` | R | `0x0000_0000` | Reserved (đọc về `0`). |
| `0x14` | `ip` | R | `0x0000_0000` | Reserved (đọc về `0`). |
| `0x18` | `div` | R/W | `0x0000_01B1` | `[15:0] div`: **`Baud = f_clk / (div + 1)`** (tối thiểu `div >= 3`; mặc định `433` = 50 MHz @ 115200 bps). |

*(Các bit không liệt kê đều đọc về `0` và bỏ qua khi ghi.)*

---

## 6. Mục tiêu Hiệu năng & Tiêu chí hoàn thành

- **Hiệu năng:** Lý tưởng `CPI = 1.0`; 0 chu kỳ phạt với Data Hazard (Forwarding/Bypass, trừ Load-Use = 1 chu kỳ); đóng băng pipeline an toàn khi OBI/Cache chưa sẵn sàng.
- **Tiêu chí hoàn thành:** Lint sạch (0 warning trên Verilator/Icarus), tổng hợp sạch không latch (Yosys/Vivado), pass 100% Verification Plan (sẽ định nghĩa ở Bước 4) và chạy tự động qua `Makefile`.
