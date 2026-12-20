# 验证计划

## 目标

按 [design_spec.md](design_spec.md) 验证 APB 外设、AXI4-Lite 桥、DDR lite 和 PCIe lite，覆盖模块级与系统级，确认寄存器、中断、非法访问、时序和 TLP 行为满足规格。

## 特性矩阵

| 特性 | 层次 | 检查方式 | 用例 |
| --- | --- | --- | --- |
| GPIO 读写与引脚 | 模块 | scoreboard + gpio_out/oe | gpio_smoke |
| GPIO 非法地址 | 模块 | PSLVERR | gpio_illegal |
| GPIO 变化中断 | 模块 | IRQ_STAT + irq 引脚 | gpio_irq |
| Timer 倒计时中断 | 模块 | IRQ 寄存器 + irq 引脚 | timer_irq |
| UART 回环与等待周期 | 模块 | RXDATA / STATUS / wait | uart_loopback |
| UART 接收中断 | 模块 | irq 引脚 | uart_irq |
| 复位值 | 模块/系统 | RAL / 读复位值 | gpio_reset, timer_reset, uart_reset, reset_values |
| 桥接访问外设 | 系统 | AXI 读写比对 | soc_smoke |
| 未映射地址 | 系统 | SLVERR | soc_illegal |
| 约束随机 | 系统 | 约束随机读写 | soc_random |
| 系统级中断 | 系统 | virtual sequence 改 gpio_in | soc_irq |
| DDR 写后读 | 模块 | 存储比对 | ddr_rw |
| DDR bank 切换 | 模块 | 跨 bank 读写 + SVA | ddr_bank |
| DDR 时序违例 | 模块 | SVA 抓住 tRCD | ddr_timing_bug |
| PCIe 配置空间 | 模块 | ID/CMD/BAR | pcie_cfg |
| PCIe BAR 访问 | 模块 | MemRd/MemWr | pcie_mem |
| PCIe 非法 TLP / 未使能 | 模块 | UR / SLVERR | pcie_illegal |
| 系统级 DDR / PCIe | 系统 | AXI 窗口访问 | soc_ddr, soc_pcie |
| 缺陷注入 | 模块/系统 | scoreboard 或 SVA 必须报错 | gpio_bug, timer_bug, soc_bridge_bug, ddr_timing_bug, pcie_id_bug |

## 策略

1. 可复用 APB master agent 做 GPIO / Timer / UART 模块级验证。
2. 可复用 AXI4-Lite master agent 做 DDR / PCIe 模块级和系统级验证。
3. 系统级增加 APB passive monitor，区分桥错误和外设错误。
4. Scoreboard 用 DPI-C 参考模型预测读数据、错误响应和 IRQ。
5. SVA 检查 APB、AXI-Lite、DDR `tRCD`/`tRP`/`tRAS`。
6. RAL 用于复位值读取。
7. 约束随机 sequence 覆盖合法与非法地址、读写和 `wstrb`。
8. 打开 `BUG_*` 宏注入缺陷，确认平台能报错。

## 覆盖目标

功能覆盖用 `covergroup`，回归合并后目标不低于 90%：

- 读写方向、错误响应、等待周期、地址区间
- `wstrb`、IRQ 产生与清除
- DDR 命令与 bank
- PCIe TLP type 与 UR
- 关键 cross：方向 x 区间，错误 x 区间

代码覆盖用 Verilator `--coverage`，报告 line / toggle。

## 通过准则

- 正常用例 `UVM_ERROR` 和 `UVM_FATAL` 为 0
- 协议与 DDR 时序断言不失败
- 缺陷注入用例必须被 scoreboard 或 SVA 抓住
- 回归报告汇总通过/失败、功能覆盖率和代码覆盖率

## 不在本期范围

完整 AXI burst、DDR PHY/DFI、PCIe LTSSM、门级仿真、形式验证。
