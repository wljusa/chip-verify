# 覆盖率与回归报告

仿真器：Verilator 5.054  
UVM：Accellera 1800.2-2020.3.1  
日期：2026-12-20

数字来自 `python3 scripts/regress.py && python3 scripts/report.py`。

## 回归结果

| 用例 | 结果 | UVM_ERROR | 说明 |
| --- | --- | --- | --- |
| gpio_smoke | PASS | 0 | GPIO 读写与引脚 |
| gpio_illegal | PASS | 0 | GPIO 非法地址返回 PSLVERR |
| gpio_irq | PASS | 0 | GPIO 变化中断，scoreboard 检查 23 次 |
| gpio_reset | PASS | 0 | GPIO 复位值与 DIR/IRQ_EN bit bash |
| timer_irq | PASS | 0 | 等待 Timer 中断，读 IRQ_STAT 并写清除，scoreboard 检查 27 次 |
| timer_reset | PASS | 0 | Timer 复位值 |
| uart_loopback | PASS | 0 | UART 回环，TX 写带等待周期 |
| uart_irq | PASS | 0 | UART 接收中断，读 RXDATA 后清除 |
| uart_reset | PASS | 0 | UART 复位值 |
| ddr_rw | PASS | 0 | DDR 写后读和部分 `wstrb` |
| ddr_bank | PASS | 0 | 跨 bank / 跨 row 访问，SVA 检查时序 |
| pcie_cfg | PASS | 0 | 配置空间读写，CfgRd0 / CfgWr0，scoreboard 检查 79 次 |
| pcie_mem | PASS | 0 | BAR 窗口和 MemRd / MemWr |
| pcie_illegal | PASS | 0 | 未使能 Memory Space、非法 TLP、非法配置偏移 |
| soc_smoke | PASS | 0 | AXI4-Lite 经桥访问 GPIO / Timer / UART |
| soc_illegal | PASS | 0 | 未映射地址和外设非法地址返回 SLVERR |
| soc_random | PASS | 0 | 约束随机读写，scoreboard 检查 518 次 |
| soc_irq | PASS | 0 | virtual sequence 拉高 gpio_in 并检查系统级中断 |
| reset_values | PASS | 0 | RAL / 寄存器复位值，含 DDR TIMING `0x633` 和 PCIe ID/BAR |
| soc_ddr | PASS | 0 | 系统级 AXI 访问 DDR 窗口 |
| soc_pcie | PASS | 0 | 系统级 AXI 访问 PCIe 配置空间和 BAR |
| gpio_bug | PASS | 3 | 注入 `BUG_GPIO_RDATA_SHIFT` 后记分板报 rdata mismatch |
| timer_bug | PASS | 21 | 注入 `BUG_TIMER_MISS_IRQ` 后记分板报 `irq_timer=0 expect=1` |
| soc_bridge_bug | PASS | 1 | 注入 `BUG_BRIDGE_NO_SLVERR` 后记分板报错误响应不符 |
| ddr_timing_bug | PASS | 0 | 注入 `BUG_DDR_TRCD` 后 SVA 报 `READ/WRITE issued before tRCD` |
| pcie_id_bug | PASS | 2 | 注入 `BUG_PCIE_BAD_ID` 后配置读和 CfgRd0 完成数据不符 |

合计 26/26。正常用例 `UVM_ERROR=0`。缺陷注入用例均被 scoreboard 或 SVA 抓住。

## 功能覆盖

回归合并后的 `covergroup` 采样点：

- 合并覆盖率：100.00%（31/31）
- 单用例平均：28.63%
- Verilator 合并 covergroup：90.0%（60/75）

覆盖点包括读写方向、错误响应、等待周期、`wstrb`、地址区间、IRQ 产生与清除、DDR ACT/READ/WRITE/PRE、PCIe CfgRd0/CfgWr0/MemRd/MemWr/非法 TLP，以及方向 x 区间、错误 x 区间、命令 x bank 等 cross。

单用例平均偏低是因为模块级用例只打开对应 DUT，DDR / PCIe / IRQ 的部分 bin 要靠其他用例补齐。回归合并后达到计划中的 90% 目标。

## 代码覆盖

Verilator `--coverage` 合并全部用例：

- 全设计 line：32.5%（4677/14403），含 UVM 库
- 全设计 toggle：47.3%（4918/10390）
- RTL line：92.2%（950/1030）

| 文件 | line |
| --- | --- |
| rtl/apb_gpio.v | 93.2% |
| rtl/apb_timer.v | 91.7% |
| rtl/apb_uart.v | 94.3% |
| rtl/axil_default_slave.v | 95.9% |
| rtl/axil_to_apb.v | 86.4% |
| rtl/axil_xbar.v | 100.0% |
| rtl/ddr_lite.v | 92.5% |
| rtl/pcie_ep_lite.v | 90.0% |
| rtl/soc_subsystem.v | 92.3% |

全设计百分比被 UVM 库拉低。面试和签核看 RTL line / toggle，以及 `report/annotate`。

## 缺陷记录

1. `BUG_GPIO_RDATA_SHIFT`：GPIO 读数据左移 1 位。`gpio_smoke` 同类读写出现 3 次 rdata mismatch。
2. `BUG_TIMER_MISS_IRQ`：Timer IRQ 引脚恒 0。`timer_irq` 在 scoreboard 上报 21 次 `irq_timer=0 expect=1`。
3. `BUG_BRIDGE_NO_SLVERR`：桥对未映射 APB 地址回 OKAY。`soc_illegal` 出现 1 次错误响应不符。
4. `BUG_DDR_TRCD`：ACT 后提前发 READ/WRITE。`ddr_sva` 报 tRCD 违例。
5. `BUG_PCIE_BAD_ID`：配置读返回错误 Vendor ID。配置空间读和 CfgRd0 完成数据各报 1 次 mismatch。

这些用例用来说明平台能抓住设计缺陷，不是当前干净 RTL 的遗留问题。
