# chip-verify

个人实践的 IP/SoC 验证平台：用 SystemVerilog/UVM 验证 APB 外设和 AXI4-Lite 到 APB 桥，覆盖模块级与系统级。

这是面试准备用的开源练习项目，不是流片或商业项目经历。

## 能做什么

- 模块级：APB GPIO / Timer / UART 的寄存器读写、非法地址、中断
- 系统级：AXI4-Lite master 经桥访问 APB 外设
- 可复用 APB、AXI4-Lite agent，含 driver、monitor、sequencer
- SVA 协议检查、scoreboard、功能覆盖
- DPI-C 参考模型比对读数据
- Python 回归与覆盖率摘要
- 可开关缺陷，用来演示记分板如何抓住读数据错位、漏中断、桥未回 SLVERR

## 5 分钟跑通

需要 Verilator 5。macOS 可用 `brew install verilator`。首次运行会把 UVM 下载到 `third_party/uvm`。

```bash
make setup
make sim TEST=soc_smoke
python3 scripts/regress.py
python3 scripts/report.py
```

默认仿真器是 Verilator。本仓库已用 Verilator 5.054 跑通 9 条回归，覆盖率计数 7/7。结果见 [docs/coverage_report.md](docs/coverage_report.md)。

商业仿真器入口：

```bash
make sim TEST=soc_smoke SIM=vcs
make sim TEST=soc_smoke SIM=xcelium
make sim TEST=soc_smoke SIM=questa
```

## 目录

```
rtl/          APB 外设、AXI-Lite 桥、系统顶层
tb/           UVM agent、env、SVA、用例、DPI-C
scripts/      回归与报告
docs/         验证计划、架构、覆盖率、面试对照
ci/           持续集成工作流草稿
```

详细说明见 [docs/verification_plan.md](docs/verification_plan.md) 和 [docs/architecture.md](docs/architecture.md)。
