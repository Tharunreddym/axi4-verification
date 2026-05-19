# Debug Story — burst_read_test seed 1

## Failure

The initial `burst_read_test` run with seed 1 completed compilation and elaboration, but the scoreboard reported a data mismatch during burst readback at address `0x00000100`.

Evidence:

- Failing log: `logs/burst_read_test_seed1_questa_FAIL.log`
- Error count: 5 UVM errors
- Scoreboard summary: 1 mismatched beat
- Final status: `*** TEST FAILED ***`

## Root Cause

The bundled master driver was driving write data on the same clock edge where the DUT sampled it. This created race-prone behavior in the write channel and caused incorrect shadow-memory comparison during the later burst readback.

## Fix

The write address, write data, and write response control timing in `tb/uvm/axi4_master_driver.sv` was updated so master-driven write signals are driven on the falling edge and are stable before the DUT samples them on the next rising edge.

## Verification

The same test and seed were rerun:

```text
+UVM_TESTNAME=burst_read_test
-sv_seed 1
```

The rerun passed with:

```text
UVM_ERROR : 0
UVM_FATAL : 0
Mismatched beats : 0
*** TEST PASSED ***
```

Evidence:

- Passing log: `logs/burst_read_test_seed1_questa.log`
