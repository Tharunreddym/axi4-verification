# Simulation Logs

This folder contains real Siemens Questa 2025.2 EDA Playground transcripts captured from seed-1 UVM runs.

Included logs:

- `base_test_seed1_questa.log` — PASS
- `burst_write_test_seed1_questa.log` — PASS
- `burst_read_test_seed1_questa_FAIL.log` — initial scoreboard mismatch debug evidence
- `burst_read_test_seed1_questa.log` — PASS after driver timing fix
- `random_stress_test_seed1_questa.log` — PASS

These logs are the source of truth for the reported pass/fail and coverage values in `reports/regression_results.json`.
