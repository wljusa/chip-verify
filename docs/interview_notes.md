# 面试对照

本仓库是个人实践项目，用来展示芯片验证岗位需要的方法，不代表商业流片经历。

## 和岗位条目的对应

- 模块级到系统级验证：APB 外设单独验证，再经 AXI4-Lite 桥做系统级访问
- 验证文档：`docs/verification_plan.md`、`docs/architecture.md`、`docs/coverage_report.md`
- SystemVerilog / SVA / UVM：agent、sequence、scoreboard、断言
- 可重用平台：APB 与 AXI-Lite agent 可单独接到不同 DUT
- 缺陷定位：`BUG_GPIO_RDATA_SHIFT`、`BUG_TIMER_MISS_IRQ`、`BUG_BRIDGE_NO_SLVERR`
- 覆盖率报告：`scripts/report.py` 汇总回归和 coverage 计数
- Python：回归调度和报告
- C/C++：DPI-C 参考模型
- AXI / APB：AXI4-Lite 与 APB3 风格握手

## 如果继续做 DDR / PCIe

同一套结构可以扩展，不必推翻平台：

- DDR：增加命令/数据 agent，scoreboard 用内存模型比对读写，SVA 检查 tRCD、tRP 一类时序窗口
- PCIe：先做 TLP 层 agent 和配置空间访问，再考虑链路训练；完整 PHY 不适合作为第一期开源练习

面试时把这两项说成后续扩展，不说成已经完成。
