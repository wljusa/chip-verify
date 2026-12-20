# 验证平台架构

```mermaid
flowchart TB
  test[UVM test] --> seq[bus_seq]
  seq --> sqr[sequencer]
  sqr --> drv[driver]
  drv --> dut[DUT]
  dut --> mon[monitor]
  mon --> scb[scoreboard]
  mon --> cov[coverage]
  scb --> dpi[DPI-C ref_model]
```

## 组件

- `apb_agent` / `axil_agent`：可复用 master agent，含 sequencer、driver、monitor
- `chip_env`：按 `chip_cfg.bus` 选择 APB 或 AXI-Lite agent，并连接 scoreboard 与 coverage
- `chip_scoreboard`：检查 `SLVERR`/`PSLVERR`，写操作更新 C 模型，读操作比对返回值
- `chip_coverage`：统计读写、错误响应、等待周期和外设地址区间
- `apb_sva` / `axil_sva`：协议断言
- `tb_top`：产生时钟复位，按 `DUT_*` 宏选择模块级或系统级 DUT

## 地址

系统级 AXI 地址：

- `0x0000` GPIO
- `0x1000` Timer
- `0x2000` UART
- 其他 `SLVERR`

模块级 APB 地址使用各外设自己的偏移。

## 复用方式

同一套 `bus_txn` 和 `bus_seq` 同时服务 APB 与 AXI-Lite。换 DUT 时只改 `tb_top` 的宏和 `chip_cfg`，agent 不用重写。

## 后续扩展

同一套结构可以接到更大的 SoC 验证：

- DDR：增加命令/数据 agent，scoreboard 用内存模型比对读写，SVA 检查 tRCD、tRP 一类时序窗口
- PCIe：先做 TLP 层 agent 和配置空间访问，再考虑链路训练
