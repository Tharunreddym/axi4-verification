# AXI4 Independent Read/Write Low-Power Controller

This folder contains an additive low-power AXI4 slave implementation. The original axi4_slave_ctrl and its existing UVM regression are unchanged.

## Implemented architecture

- Independent read-path and write-path ACTIVE/SLEEP/WAKE state machines.
- Separate latch-based clock-gating models for the read and write FSMs.
- Read wake-up is triggered by ARVALID; write wake-up is triggered by AWVALID or WVALID.
- READY remains low while a path is asleep or waking, so the master holds the request until the path is available.
- The read path remains active through RVALID backpressure.
- The write path remains active through WDATA transfer and B-channel response backpressure.
- Idle timeout and wake-up latency are parameterized.

## Run

From the repository root:

    make -C low_power test

The self-checking test writes a word, lets the write path sleep, wakes the read path for readback, checks that opposite paths remain asleep, and verifies that a stalled read response prevents read-path sleep.

## Integration notes and limits

The low-power variant is a separate AXI4 slave implementation for comparison with the baseline. It supports the repository's 32-bit, byte-addressable memory example, FIXED/INCR burst addressing, and one outstanding read and one outstanding write path. It does not add multiple outstanding IDs, interleaving, exclusive accesses, or all AXI4 corner cases.

The clock-gating model is latch-based RTL for simulation. Replace it with characterized library ICG cells and verify generated clocks with STA/clock-tree tools. No physical power reduction or post-layout result is claimed.
