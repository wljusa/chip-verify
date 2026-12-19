# 验证计划

## 目标

验证 APB GPIO / Timer / UART，以及 AXI4-Lite 到 APB 桥组成的子系统，确认寄存器访问、非法地址响应、等待周期和中断相关行为满足设计规格。本项目是个人实践，不是流片项目。

## 范围

模块级：

- APB GPIO：输出、方向、输入采样、非法地址 `PSLVERR`
- APB Timer：加载、使能、倒计时后的状态读取
- APB UART：使能、回环发送后读回接收数据，TX 写带 1 个等待周期

系统级：

- AXI4-Lite 写读经桥到达对应 APB 外设
- 未映射地址返回 `SLVERR`
- 随机读写覆盖 GPIO / Timer / UART 和非法地址

不在本期范围：完整 AXI burst、DDR、PCIe、门级仿真、形式验证。

## 策略

1. 用可复用 APB master agent 做模块级验证。
2. 用可复用 AXI4-Lite master agent 做系统级验证。
3. Monitor 把完成的传输送给 scoreboard 和 coverage。
4. Scoreboard 用 DPI-C 参考模型预测读数据和错误响应。
5. SVA 检查 APB SETUP/ACCESS 和 AXI-Lite VALID 保持规则。
6. 打开 `BUG_*` 宏注入缺陷，确认记分板能报错。

## 通过准则

- 正常用例 `UVM_ERROR` 和 `UVM_FATAL` 为 0
- 协议断言不失败
- 缺陷注入用例必须被 scoreboard 抓住
- 回归报告能汇总通过/失败和覆盖率计数

## 用例

| 用例 | 层次 | 目的 |
| --- | --- | --- |
| gpio_smoke | 模块 | GPIO 读写 |
| gpio_illegal | 模块 | GPIO 非法地址 |
| timer_irq | 模块 | Timer 加载与使能 |
| uart_loopback | 模块 | UART 回环与等待周期 |
| soc_smoke | 系统 | 桥接访问三个外设 |
| soc_illegal | 系统 | 未映射地址与外设非法地址 |
| soc_random | 系统 | 随机读写 |
| gpio_bug | 模块 | 注入读数据错位 |
| soc_bridge_bug | 系统 | 注入桥未回 SLVERR |
