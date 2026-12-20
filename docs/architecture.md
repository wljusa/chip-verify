# 验证平台架构

```mermaid
flowchart TB
  test[UVM test] --> vseq[virtual sequence]
  vseq --> vsqr[virtual sequencer]
  vsqr --> busSeq[bus sequence]
  vsqr --> sideSeq[sideband sequence]
  busSeq --> agent[APB or AXI-Lite agent]
  agent --> dut[DUT]
  dut --> mon[bus monitor]
  dut --> irqMon[IRQ monitor]
  dut --> apbMon[APB passive monitor]
  mon --> scb[scoreboard]
  irqMon --> scb
  apbMon --> scb
  mon --> cov[covergroups]
  scb --> dpi[DPI-C ref_model]
  ral[RAL] --> agent
```

## 组件

- `apb_agent` / `axil_agent`：可复用 master agent，含 sequencer、driver、monitor。AXI driver/monitor 和 APB driver 使用 clocking block；APB monitor 在 posedge 后 1ns 采样，以便看到 UART 等待周期的寄存器 PREADY
- `chip_vseqr`：系统级同时调度总线 sequence 和 GPIO/UART 侧带激励
- `chip_env`：按 `chip_cfg` 选择总线 agent，连接 scoreboard、coverage、RAL
- `chip_scoreboard`：检查错误响应、读数据和 IRQ 引脚
- `chip_coverage`：`covergroup` 统计方向、区间、错误、等待、`wstrb`、IRQ、DDR 命令、PCIe TLP
- `apb_sva` / `axil_sva` / `ddr_sva`：协议和时序断言
- `tb_top`：时钟复位，按 `DUT_*` 宏选择模块级或系统级 DUT，每拍推进 C 模型

## 地址

系统级 AXI 地址见 [design_spec.md](design_spec.md)。模块级 APB 使用外设偏移；模块级 DDR / PCIe 使用与系统相同的 AXI 地址。

## 复用方式

同一套 `bus_txn` 和 `bus_seq` 同时服务 APB 与 AXI-Lite。换 DUT 时只改 `tb_top` 的宏和 `chip_cfg`。

## 范围说明

AXI 接口是 AXI4-Lite 单拍访问。DDR 是命令时序切片，PCIe 是配置空间和 TLP 切片。
