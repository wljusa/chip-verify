# 覆盖率与回归报告

仿真器：Verilator 5.054  
UVM：Accellera 1800.2-2020.3.1  
日期：2026-12-19

## 回归结果

| 用例 | 结果 | UVM_ERROR | 说明 |
| --- | --- | --- | --- |
| gpio_smoke | PASS | 0 | GPIO 读写 |
| gpio_illegal | PASS | 0 | GPIO 非法地址返回 PSLVERR |
| timer_irq | PASS | 0 | Timer 加载与使能 |
| uart_loopback | PASS | 0 | UART 回环，TX 写带等待周期 |
| soc_smoke | PASS | 0 | AXI4-Lite 经桥访问三个外设 |
| soc_illegal | PASS | 0 | 未映射地址和外设非法地址返回 SLVERR |
| gpio_bug | PASS | 3 | 注入 `BUG_GPIO_RDATA_SHIFT` 后记分板报错，符合预期 |
| soc_bridge_bug | PASS | 2 | 注入 `BUG_BRIDGE_NO_SLVERR` 后记分板报错，符合预期 |
| soc_random | PASS | 0 | 30 次随机读写 |

合计 9/9。

## 功能覆盖

回归合并后的计数：

- write: 32
- read: 32
- error: 16
- wait: 14
- gpio: 33
- timer: 6
- uart: 7
- unmap: 18
- bins: 7/7

覆盖点包括读写方向、错误响应、等待周期，以及 GPIO / Timer / UART / 未映射地址。

## 缺陷记录

1. `BUG_GPIO_RDATA_SHIFT`：GPIO 读数据左移 1 位。`gpio_smoke` 同类读写在记分板上出现 3 次 rdata mismatch。
2. `BUG_BRIDGE_NO_SLVERR`：桥对未映射地址返回 OKAY。`soc_illegal` 在记分板上出现 2 次错误响应不符。

这两条用来说明平台能抓住设计缺陷，不是当前干净 RTL 的遗留问题。
