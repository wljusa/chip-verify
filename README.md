# chip-verify

IP/SoC 验证平台：用 SystemVerilog/UVM 验证 APB 外设、AXI4-Lite 桥、DDR lite 命令时序切片和 PCIe lite 配置空间/TLP 切片，覆盖模块级与系统级。

## 能做什么

- 模块级：APB GPIO / Timer / UART 的寄存器读写、非法地址、中断和复位值
- 模块级：DDR lite 写后读、bank 切换、`tRCD`/`tRP`/`tRAS` 断言
- 模块级：PCIe 配置空间、CfgRd0/CfgWr0、BAR 窗口、非法 TLP 和未使能 Memory Space
- 系统级：AXI4-Lite master 经互联访问 APB 外设、DDR 窗口和 PCIe 窗口
- 可复用 APB、AXI4-Lite agent，含 driver、monitor、sequencer、clocking block
- 约束随机、RAL 复位值读取、virtual sequence、SVA、DPI-C 参考模型、IRQ 引脚检查
- `covergroup` 功能覆盖和 Verilator 代码覆盖
- Python 回归与覆盖率摘要
- 可开关缺陷，用于确认记分板或 SVA 能抓住读数据错位、漏中断、桥未回 SLVERR、DDR 时序违例和错误 Vendor ID

## 5 分钟跑通

需要 Verilator 5 和 Z3。macOS 可用 `brew install verilator z3`。首次运行会把 UVM 下载到 `third_party/uvm`。

```bash
make setup
make sim TEST=soc_smoke
python3 scripts/regress.py
python3 scripts/report.py
```

默认仿真器是 Verilator。本仓库已用 Verilator 5.054 跑通 26 条回归。功能覆盖合并后 31/31，RTL line 覆盖 92.2%。结果见 [docs/coverage_report.md](docs/coverage_report.md)。

商业仿真器入口：

```bash
make sim TEST=soc_smoke SIM=vcs
make sim TEST=soc_smoke SIM=xcelium
make sim TEST=soc_smoke SIM=questa
```

本机以 Verilator 为实测路径。VCS / Xcelium / Questa 入口已补上 UVM 和 DPI 编译命令。

## 目录

```
rtl/          APB 外设、AXI-Lite 桥/互联、DDR lite、PCIe lite、系统顶层
tb/           UVM agent、env、RAL、SVA、用例、DPI-C
scripts/      回归与报告
docs/         设计规格、验证计划、架构、覆盖率
ci/           持续集成工作流草稿
```

详细说明见 [docs/design_spec.md](docs/design_spec.md)、[docs/verification_plan.md](docs/verification_plan.md) 和 [docs/architecture.md](docs/architecture.md)。

## 范围

已完成：APB/AXI-Lite 从 IP 到子系统验证、可重用 UVM 平台、SVA、RAL、约束随机、功能/代码覆盖、DDR 命令时序切片、PCIe 配置空间和 TLP 切片。

未做：完整 AXI burst、DDR PHY/DFI、PCIe LTSSM、门级仿真、形式验证、真实流片 tape-out。
