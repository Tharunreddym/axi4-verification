# AXI4 Memory Controller — UVM Verification Environment

SystemVerilog/UVM verification project for an AXI4 slave memory controller. The repository contains RTL, a UVM testbench architecture, SVA protocol checks, functional coverage models, and a Python regression runner.

> Current status: initial seed-1 regression completed on Siemens Questa 2025.2 through EDA Playground. Captured simulator logs are included under `logs/`, and the dashboard reads real values from `reports/regression_results.json`. No UCDB coverage database or coverage-closure signoff is claimed.

![Repository Structure](docs/img4_repo_structure.png)

---

## Project Structure

```text
axi4_verification/
├── rtl/
│   └── axi4_slave_ctrl.sv
├── tb/
│   ├── interfaces/axi4_if.sv
│   ├── uvm/
│   │   ├── axi4_pkg.sv
│   │   ├── axi4_seq_item.sv
│   │   ├── axi4_master_driver.sv
│   │   ├── axi4_slave_driver.sv
│   │   ├── axi4_monitor.sv
│   │   ├── axi4_scoreboard.sv
│   │   ├── axi4_coverage.sv
│   │   ├── axi4_master_agent.sv
│   │   ├── axi4_slave_agent.sv
│   │   ├── axi4_env.sv
│   │   └── axi4_sequences.sv
│   ├── tests/
│   │   ├── base_test.sv
│   │   ├── burst_write_test.sv
│   │   ├── burst_read_test.sv
│   │   └── random_stress_test.sv
│   └── top/axi4_tb_top.sv
├── assertions/axi4_assertions.sv
├── scripts/run_regression.py
├── reports/coverage_dashboard.html
└── logs/
```

---

## UVM Architecture

```text
uvm_test_top
  └── env
        ├── master_agent [ACTIVE]
        │     ├── driver
        │     ├── monitor
        │     └── sequencer
        ├── slave_agent  [PASSIVE when RTL DUT is used]
        │     └── monitor
        ├── scoreboard
        └── coverage_coll
```

This hierarchy was printed by the real `print_topology()` call during the seed-1 Questa runs. See `logs/base_test_seed1_questa.log` and `docs/img1_uvm_hierarchy.png`.

---

## DUT — `axi4_slave_ctrl`

| Feature | Detail |
|---|---|
| Channels | AW, W, B, AR, R |
| Burst types | FIXED and INCR |
| Bus width | 32-bit data, 32-bit address |
| ID width | 4-bit |
| Memory | Internal byte-addressable SRAM, 4 KB default |
| Implementation | Separate write-path and read-path FSMs |

---

## Verification Components

| Component | Description |
|---|---|
| `axi4_master_agent` | Active agent that drives AXI4 transactions into the DUT |
| `axi4_slave_agent` | Passive observation agent when the RTL slave is instantiated |
| `axi4_monitor` | Captures read/write activity and publishes transactions through analysis ports |
| `axi4_scoreboard` | Shadow-memory model for read-after-write data checking |
| `axi4_coverage` | Functional coverage model for burst type, length, size, address range, response, and strobes |
| `axi4_assertions` | SVA protocol checks bound to the AXI4 interface |
| `run_regression.py` | Helper script for VCS, Questa, and Xcelium command generation and log parsing |

---

## Test Plan

| Test | Purpose |
|---|---|
| `base_test` | Smoke test using a write/read sequence |
| `burst_write_test` | Exercises incrementing write bursts |
| `burst_read_test` | Exercises read bursts after memory initialization/write traffic |
| `random_stress_test` | Runs mixed constrained-random AXI4 traffic |

The initial seed-1 regression has been run on Siemens Questa 2025.2 through EDA Playground. Logs are included under `logs/`.
---

## Seed-1 Questa Regression Results

| Test | Seed | Status | UVM Errors | UVM Fatals | Mismatched Beats | Log |
|---|---:|---|---:|---:|---:|---|
| `base_test` | 1 | PASS | 0 | 0 | 0 | `logs/base_test_seed1_questa.log` |
| `burst_write_test` | 1 | PASS | 0 | 0 | 0 | `logs/burst_write_test_seed1_questa.log` |
| `burst_read_test` | 1 | PASS after debug fix | 0 | 0 | 0 | `logs/burst_read_test_seed1_questa.log` |
| `random_stress_test` | 1 | PASS | 0 | 0 | 0 | `logs/random_stress_test_seed1_questa.log` |

The initial `burst_read_test` seed-1 run failed with a scoreboard mismatch at address `0x00000100`. The failing log is preserved as `logs/burst_read_test_seed1_questa_FAIL.log`. The fix and rerun are documented in `docs/debug_story_burst_read_seed1.md`.


---

## Scoreboard

The scoreboard uses a byte-addressable shadow memory model. Write transactions update expected memory contents per byte lane, and read transactions compare observed read data against the expected shadow value.

```text
Write: shadow_mem[address + byte_lane] = WDATA byte when WSTRB lane is active
Read : compare RDATA byte lanes against shadow_mem[address + byte_lane]
```

---

## SVA Assertions

The project includes 19 assertion labels in `assertions/axi4_assertions.sv`, covering VALID/READY stability, reset behavior, and basic write-response ordering.


| Area | Example checks |
|---|---|
| AW channel | AWVALID, AWADDR, AWLEN, and AWBURST stability while waiting for AWREADY |
| W channel | WVALID, WDATA, WSTRB, and WLAST stability while waiting for WREADY |
| B channel | BVALID/BRESP stability and response ordering after a write address handshake |
| AR channel | ARVALID and ARADDR stability while waiting for ARREADY |
| R channel | RVALID, RDATA, and RLAST stability while waiting for RREADY |
| Reset | VALID signals low after reset release |

---

## Functional Coverage Model

Coverage is implemented in `tb/uvm/axi4_coverage.sv`.

| Covergroup | Covered items |
|---|---|
| `cg_write` | Burst type, burst length, burst size, address range, response, type × length, type × size |
| `cg_read` | Burst type, burst length, burst size, address range, response, type × length |
| `cg_strobe` | Full-byte, single-byte, halfword, and default strobe patterns |

The following functional coverage percentages were printed by real Questa simulation logs. These are functional covergroup summaries printed by the testbench, not a UCDB coverage-closure report.

| Test | Write CG | Read CG | Strobe CG | Status |
|---|---:|---:|---:|---|
| `base_test` | 38.7% | 42.4% | 14.3% | PASS |
| `burst_write_test` | 49.4% | 54.9% | 14.3% | PASS |
| `burst_read_test` | 53.6% | 71.5% | 14.3% | PASS after debug fix |
| `random_stress_test` | 75.6% | 82.6% | 14.3% | PASS |

---

## Running the Regression

Requires a licensed simulator with UVM support.

```bash
# VCS
python scripts/run_regression.py --sim vcs --seed 1

# Questa
python scripts/run_regression.py --sim questa --seed 1

# Xcelium
python scripts/run_regression.py --sim xcelium --seed 1
```

Run a single test while debugging:

```bash
python scripts/run_regression.py --sim questa --tests base_test --seed 1
```

After a successful run, the script writes:

```text
reports/regression_results.json
work/logs/<test>.log
```

Copy important simulator transcripts into `logs/` before publishing them as project evidence.

---

## Coverage Dashboard

Open:

```text
reports/coverage_dashboard.html
```

The dashboard now loads real seed-1 simulation data from `reports/regression_results.json`. `reports/regression_results.template.json` remains a schema example only.

---

## Honest Project Status

| Item | Status |
|---|---|
| RTL source | Present |
| UVM components | Present |
| Test classes | Present |
| SVA source | Present |
| Coverage model | Present |
| Regression script | Present |
| Real simulator transcript | Included under `logs/` |
| Real functional coverage summary | Included in logs and `reports/regression_results.json` |
| Debugged simulator failure story | Included in `docs/debug_story_burst_read_seed1.md` |
| UCDB coverage database/report | Not claimed |

---

## Safe Resume/LinkedIn Wording

Built and ran a UVM-based AXI4 memory controller verification environment with master/slave agents, protocol monitors, a shadow-memory scoreboard, SVA protocol checks, functional coverage models, and Python regression automation. Completed initial seed-1 Questa regression on EDA Playground and debugged a burst-read scoreboard mismatch by fixing master-driver write-channel timing.

Do not claim 20-seed regression, 95% coverage, UCDB coverage closure, or sign-off from this repository. The current evidence supports only the included seed-1 Questa logs and functional coverage summaries.
