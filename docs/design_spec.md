# 设计规格

本文描述 chip-verify 练习子系统的功能、寄存器和地址图。验证平台按本规格检查行为。

## 范围

- APB GPIO / Timer / UART
- AXI4-Lite 到 APB 桥
- DDR lite：命令时序和简化存储窗口
- PCIe lite：配置空间、TLP 寄存器和 BAR 窗口
- 系统级 AXI4-Lite 互联

不在范围：完整 AXI burst、DDR PHY/DFI、PCIe LTSSM/链路训练、门级仿真、形式验证。

## 时钟复位

单时钟 `clk`，低有效复位 `rst_n`。复位后寄存器回到下表复位值。

## 系统地址图

| 地址 | 模块 |
| --- | --- |
| `0x0000_0000` | GPIO |
| `0x0000_1000` | Timer |
| `0x0000_2000` | UART |
| `0x0000_3000` | DDR lite 控制寄存器 |
| `0x0000_4000` | PCIe 配置空间 |
| `0x0000_5000` | PCIe TLP 窗口 |
| `0x8000_0000` | DDR 数据窗口 |
| `0x9000_0000` | PCIe BAR 窗口，需 BAR0 匹配且 Memory Space Enable |
| 其他 | `SLVERR` |

模块级 APB 外设只使用各自 `addr[7:0]`。模块级 DDR / PCIe 直接挂 AXI4-Lite，地址与系统图相同。

## GPIO

| 偏移 | 名称 | 访问 | 复位 | 说明 |
| --- | --- | --- | --- | --- |
| `0x00` | DATA_OUT | RW | 0 | `gpio_out = DATA_OUT[7:0]` |
| `0x04` | DATA_IN | RO | 采样值 | `gpio_in` |
| `0x08` | DIR | RW | 0 | `gpio_oe = DIR[7:0]` |
| `0x0C` | IRQ_EN | RW | 0 | 按位使能 |
| `0x10` | IRQ_STAT | RW1C | 0 | 输入变化置位，写 1 清除 |

`irq = |(IRQ_STAT & IRQ_EN)`。非法偏移返回 `PSLVERR`。

## Timer

| 偏移 | 名称 | 访问 | 复位 | 说明 |
| --- | --- | --- | --- | --- |
| `0x00` | CTRL | RW | 0 | bit0 enable，bit1 irq_en |
| `0x04` | LOAD | RW | 0 | 写入同时装载 COUNT |
| `0x08` | COUNT | RO | 0 | 使能后每拍减 1 |
| `0x0C` | IRQ | RW1C | 0 | 计数到 0 置位，写 bit0 清除 |

计数到 0 后停止并使能清零。`irq = IRQ_STAT & irq_en`。

## UART

| 偏移 | 名称 | 访问 | 复位 | 说明 |
| --- | --- | --- | --- | --- |
| `0x00` | TXDATA | WO | 0 | 写发送；ACCESS 插入 1 个等待周期 |
| `0x04` | RXDATA | RO | 0 | 读后清除 rx_valid |
| `0x08` | STATUS | RO | `0x1` | bit0 tx_ready，bit1 rx_valid |
| `0x0C` | CTRL | RW | 0 | bit0 enable，bit1 loopback |

回环发送 8 拍后把数据写入 RXDATA 并置 rx_valid。非回环且 enable 时，`uart_rx=0` 产生接收数据 `0xA5`。`irq = rx_valid & enable`。

## AXI4-Lite 到 APB 桥

- 只接受单拍读写
- `addr[15:12]` 选择 GPIO / Timer / UART
- 外设 `PSLVERR` 映射为 `SLVERR`
- 桥内 APB 超时返回 `SLVERR`

## DDR lite

单 rank、4 bank、每 bank 16 row、每 row 16 个 32-bit 字。无 PHY、无 DFI。

时序参数，单位为时钟周期：

- `tRCD = 3`
- `tRP = 3`
- `tRAS = 6`

命令：`ACT`、`READ`、`WRITE`、`PRE`。控制器对数据窗口访问自动开关页：必要时先 `PRE`，再 `ACT`，再 `READ`/`WRITE`，并满足上述间隔。

| 偏移 | 名称 | 访问 | 复位 | 说明 |
| --- | --- | --- | --- | --- |
| `0x00` | TIMING | RO | `0x633` = `{tRAS,tRP,tRCD}` | 时序参数，各 4 bit |
| `0x04` | STATUS | RO | 0 | bit0 busy；读该寄存器时本次访问尚未结束，读回值为 1 |

数据窗口地址：`bank=addr[13:12]`，`row=addr[11:8]`，`col=addr[7:2]`。窗口支持 `wstrb` 字节写。

## PCIe lite

不做 LTSSM 和 PHY。软件通过配置空间和 TLP 窗口访问 endpoint。

配置空间：

| 偏移 | 名称 | 访问 | 复位 | 说明 |
| --- | --- | --- | --- | --- |
| `0x00` | ID | RO | `0x5678_1234` | Device ID / Vendor ID |
| `0x04` | CMD_STAT | RW | 0 | bit1 Memory Space Enable |
| `0x08` | BAR0 | RW | `0x9000_0000` | BAR 基址，低 8 位只读 0 |

TLP 窗口：

| 偏移 | 名称 | 访问 | 复位 | 说明 |
| --- | --- | --- | --- | --- |
| `0x00` | TLP_CTRL | RW | 0 | `[3:0]` type，bit8 写 1 发起 |
| `0x04` | TLP_ADDR | RW | 0 | 配置偏移或 BAR 内偏移 |
| `0x08` | TLP_DATA | RW | 0 | 写数据 |
| `0x0C` | TLP_RDATA | RO | 0 | 完成数据 |
| `0x10` | TLP_STATUS | RO | 0 | bit0 done，bit1 UR |

TLP type：`0=CfgRd0`，`1=CfgWr0`，`2=MemRd`，`3=MemWr`，其他为非法并置 UR。未使能 Memory Space 时 MemRd/MemWr 置 UR。BAR 窗口 256 字节。

## 缺陷注入

| 宏 | 行为 |
| --- | --- |
| `BUG_GPIO_RDATA_SHIFT` | GPIO 读数据左移 1 位 |
| `BUG_TIMER_MISS_IRQ` | Timer IRQ 引脚恒 0 |
| `BUG_BRIDGE_NO_SLVERR` | 桥对未映射 APB 地址回 OKAY |
| `BUG_DDR_TRCD` | ACT 后提前发 READ/WRITE |
| `BUG_PCIE_BAD_ID` | 配置读返回错误 Vendor ID |
