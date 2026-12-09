# Microarchitecture Specification (uArch): RV32I Pipelined SoC

Tài liệu này định nghĩa chi tiết kiến trúc phần cứng (sơ đồ khối, timing pipeline với OBI, bảng Hazard/Forwarding, FSM của Cache/Bridge/UART và cấu trúc module RTL) để triển khai [01_design_spec.md](file:///home/hoinguyen/Documents/HUST/RISCV_5_Stage_Pipelined_processor/docs/01_design_spec.md) theo 3 Milestone.

---

## 1. Sơ đồ khối hệ thống (`riscv_soc`)

![RISC-V SoC Architecture](figures/soc_architecture.png)

- **Tính lắp ghép theo Milestone (Plug-and-Play qua chuẩn OBI):**
  - **M1:** `riscv_core` nối thẳng `main_imem` và `main_dmem`.
  - **M2:** Chèn `dmem_decoder` + `obi2apb_bridge` + `uart_apb` trên bus dữ liệu.
  - **M3:** Chèn `l1_icache` và `l1_dcache` giữa `riscv_core` và `main_imem`/`main_dmem` (**không cần sửa `riscv_core`**).

---

## 2. Vi kiến trúc `riscv_core` (Pipeline 5 tầng + OBI)

![5-Stage Pipeline Datapath](figures/pipeline_datapath.png)

### 2.1 Phân bổ 5 tầng & Timing đồng bộ với OBI (CPI = 1.0 khi Hit)

| Tầng | Chức năng chính | Tương tác Bus OBI |
| :---: | :--- | :--- |
| **IF** | Giữ `PCF`, phát yêu cầu đọc lệnh `i_req` (`addr = PCF`). | Khi `i_req && i_gnt`: cập nhật `PCF <= PC_next`, lưu `PCD_inflight <= PCF`, bật `i_outstanding = 1`. |
| **ID** | Nhận `i_rdata` (từ `i_rvalid` chu kỳ trước) làm `instrD`; giải mã lệnh (`controller`), mở rộng hằng số (`imm_gen`), đọc `reg_file` (có WB->ID bypass). | Nếu `i_rvalid` về lúc pipeline đang bị `d_wait` hoặc `lw_stall`, lưu tạm vào **1-entry Skid Buffer** (`if_buf`) để không mất lệnh. Nếu `PCSrcE` xảy ra khi `i_outstanding=1`, bật cờ `if_kill` để bỏ lệnh cũ khi `i_rvalid` về. |
| **EX** | Forwarding Mux (`SrcAE`, `WriteDataE`), ALU, tính điều kiện rẽ nhánh (`branch_taken`), tính `PCTargetE`, quyết định `PCSrcE`. | `PCTargetE = JumpRegE ? ((SrcAE + ImmExtE) & ~32'd1) : (PCE + ImmExtE)` (đảm bảo `JALR` có forwarding và xóa bit 0). |
| **MEM** | Nếu `MemReadM \| MemWriteM`: tạo `wstrb` & `wdata` căn lề theo byte-lane, phát `d_req` ra D-OBI. | Khi `d_req && d_gnt`: lệnh đi tiếp sang **WB** ở cạnh lên kế tiếp và bật `d_outstanding = 1` (0 chu kỳ stall khi Hit!). |
| **WB** | Nhận `d_rdata` khi `d_rvalid == 1`, tách byte/halfword & mở rộng dấu/0 theo `funct3W` và `ALUResultW[1:0]`; chọn `ResultW` (`ALUResultW` / `LoadDataW` / `PCPlus4W`) ghi vào `reg_file`. | Nếu `d_outstanding && !d_rvalid`: bật `d_wait = 1` -> đóng băng toàn bộ pipeline chờ dữ liệu hoặc xác nhận ghi xong. |

### 2.2 Cơ chế Global Stall (Đóng băng sạch khi chờ OBI)
- `imem_wait = (i_outstanding && !i_rvalid) || (!i_outstanding && !if_buf_valid && !i_gnt)`
- `dmem_wait = (d_outstanding && !d_rvalid) || (is_mem_op_M && !d_gnt)`
- `global_stall = imem_wait | dmem_wait`
- Khi `global_stall == 1`: giữ nguyên `PC`, `IF/ID`, `ID/EX`, `EX/MEM`, `MEM/WB`; khóa `RegWriteW` vào `reg_file` (`we = RegWriteW & ~global_stall`).

### 2.3 Bảng xử lý Hazard & Forwarding (`hazard_unit`)

![Pipeline Hazard Handling](figures/pipeline_hazards.png)

Toàn bộ mạch tổ hợp dùng `always @(*)`. `controller` xuất thêm 2 bit `UseRs1D` và `UseRs2D` để triệt tiêu forwarding/stall giả:
- `UseRs1 = 0` với `LUI`, `AUIPC`, `JAL`; `UseRs1 = 1` với các lệnh còn lại.
- `UseRs2 = 1` chỉ với `R-Type`, `S-Type`, `B-Type`.

| Tín hiệu | Điều kiện logic chính xác | Mục đích |
| :--- | :--- | :--- |
| **Giá trị Forward từ MEM** | `MemFwdData = (ResultSrcM == 2'b10) ? PCPlus4M : ALUResultM` | Forward đúng `PC+4` cho `JAL`/`JALR` ở tầng MEM. |
| **`ForwardAE`** | `2'b10` nếu `UseRs1E && RegWriteM && (RdM != 0) && (Rs1E == RdM)`<br>`2'b01` nếu `UseRs1E && RegWriteW && (RdW != 0) && (Rs1E == RdW)`<br>`2'b00` nếu không thỏa. | Chống forwarding giả đè lên `AUIPC`/`LUI` và miễn nhiễm `x0`. |
| **`ForwardBE`** | Tương tự `ForwardAE` (dùng `Rs2E`, ưu tiên MEM trước WB). | Forward cho `SrcBE` và `WriteDataE` (Store). |
| **`lw_stall`** | `MemReadE && (RdE != 0) && ((UseRs1D && Rs1D == RdE) \|\| (UseRs2D && Rs2D == RdE))` | Tránh stall nhầm khi `RdE == x0` hoặc lệnh I/U/J không dùng `Rs2D`. |
| **`StallF / StallD`** | `lw_stall \| global_stall` | Giữ IF/ID khi Load-Use hoặc chờ OBI. |
| **`FlushD`** | `PCSrcE && !global_stall` | Xóa lệnh nạp nhầm khi nhảy/rẽ nhánh. |
| **`FlushE`** | `(lw_stall \| PCSrcE) && !global_stall` | Chèn NOP vào EX khi Load-Use hoặc nhảy. |

---

## 3. Vi kiến trúc L1 Cache (`l1_icache` & `l1_dcache`)

![Direct-Mapped L1 Cache Structure](figures/cache_structure.png)

- **Cấu trúc mảng nhớ (mặc định 1 KB):** `NUM_LINES = 64`, `WORDS_PER_LINE = 4`.
  - `data_ram[0:63][0:3]` (32-bit/word), `tag_ram[0:63]` (22-bit), `valid_reg[63:0]` (reset đồng bộ về `0`).
  - Tách địa chỉ: `tag = addr[31:10]`, `idx = addr[9:4]`, `word_off = addr[3:2]`.
  - Điều kiện Hit: `hit = valid_reg[idx] && (tag_ram[idx] == tag)`.

### 3.1 FSM điều khiển Cache (`l1_icache` & `l1_dcache`)

![L1 Cache Controller FSM](figures/cache_fsm.png)

- **L1 I-Cache:** Chỉ sử dụng nhánh đọc phía trên (`IDLE -> REFILL -> RESP`).
- **L1 D-Cache (Write-Through, No-Write-Allocate):** Sử dụng thêm nhánh `WRITE_MEM` (nếu Write Hit thì cập nhật byte trong Cache đồng thời ghi xuống `main_dmem`; nếu Write Miss thì ghi thẳng xuống `main_dmem`).
- Khi `IDLE`, `cpu_gnt = 1'b1`. Khi đang ở `REFILL` / `WRITE_MEM` / `RESP`, `cpu_gnt = 1'b0` (đúng quy tắc OBI single-outstanding).

---

## 4. Vi kiến trúc Giao thức OBI, `dmem_decoder`, `obi2apb_bridge` & `uart_apb`

![OBI v1.2 & AMBA APB3 Timing](figures/obi_apb_timing.png)

### 4.1 `dmem_decoder` (Address Decoder)
- Giải mã theo địa chỉ: `sel_uart = (d_addr[31:8] == 24'h1000_00)`.
- Định tuyến `req`/`gnt` theo `sel_uart`; chốt `sel_uart_q` tại `d_req && d_gnt` để chọn đúng nguồn trả `rvalid`/`rdata` (từ D-Cache hay từ APB3 Bridge) ở pha Response.

### 4.2 `obi2apb_bridge` (FSM 2 trạng thái chuẩn AMBA APB3)
- **`IDLE`:** `obi_gnt = 1`, `psel = 0`, `penable = 0`. Khi `obi_req`: chốt `paddr`, `pwrite`, `pwdata`, chuyển sang `SETUP`.
- **`SETUP` (1 chu kỳ):** `psel = 1`, `penable = 0`, `obi_gnt = 0` -> chuyển sang `ACCESS`.
- **`ACCESS`:** `psel = 1`, `penable = 1`. Khi `pready == 1`: bật `obi_rvalid = 1`, `obi_rdata = prdata` -> về `IDLE`.

### 4.3 `uart_apb` (SiFive UART + 2-FF Synchronizer)

![UART APB3 Internal Architecture](figures/uart_architecture.png)

- **APB3 Slave:** Đáp ứng 0 wait-state (`pready = 1`, `pslverr = 0`). Đọc/ghi các thanh ghi theo bảng ở Mục 5 của Spec; ghi `txdata` chỉ kích hoạt TX khi `!tx_busy && txen`; đọc `rxdata` khi `!rx_empty` sẽ tự động đặt `rx_empty <= 1`.
- **TX FSM:** `IDLE` (`uart_tx=1`) -> `START` (`0`, `div+1` chu kỳ) -> `DATA` (8 bit LSB-first) -> `STOP1` (`1`) -> (`STOP2` nếu `nstop==1`) -> `IDLE`.
- **RX FSM:** `uart_rx` -> 2-FF Synchronizer (`rx_s1`, `rx_s2`) -> `IDLE` (bắt cạnh xuống khi `rxen==1`) -> `START` (đợi `(div+1)/2` để lấy mẫu giữa bit, kiểm tra vẫn `== 0`) -> `DATA` (lấy mẫu 8 bit mỗi `div+1` chu kỳ) -> `STOP` (chốt byte vào `rx_data`, đặt `rx_empty <= 0`) -> `IDLE`.

---

## 5. Cấu trúc thư mục & Quy ước đặt tên RTL

Chuẩn hóa toàn bộ file mới vào thư mục `rtl/` và `tb/` (tên file trùng khít tên module `snake_case`, giữ nguyên `Source_Codes/` cũ làm bản đối chiếu cho tới khi hoàn tất):

```text
rtl/
├── core/
│   ├── riscv_core.v        # Top core (I-OBI + D-OBI)
│   ├── controller.v        # Main + ALU decoder (UseRs1/UseRs2, no X)
│   ├── datapath.v          # 5-stage pipeline + OBI IF/MEM control
│   ├── alu.v               # ALU + Branch comparator (blocking '=' only)
│   ├── reg_file.v          # 32x32 GPR, sync reset, WB->ID bypass
│   └── hazard_unit.v       # Forwarding + Load-Use Stall + Flush
├── mem/
│   ├── obi_sram.v          # Tham số hóa cho main_imem & main_dmem (MEM_LATENCY)
│   ├── l1_icache.v         # Direct-mapped I-Cache (M3)
│   └── l1_dcache.v         # Direct-mapped Write-Through D-Cache (M3)
├── periph/
│   ├── dmem_decoder.v      # Cacheable vs MMIO OBI demux (M2)
│   ├── obi2apb_bridge.v    # OBI -> AMBA APB3 bridge (M2)
│   └── uart_apb.v          # SiFive UART TX/RX APB3 slave (M2)
└── riscv_soc.v             # Top-level SoC
```
