# SPI stimulus and coverage

Turnaround counts driven words before input and dummy counts clocks. Match mode, bit order and lane count at both ends.

The active agent supplies cfg to its sequencer. Use the block sequence for combinations or a named variant for a fixed constraint. The sequence randomizes at start if the caller has not randomized it. Each start consumes one configuration. Read last_item after completion. A window holds the sequencer until all slots complete or the watchdog aborts it. Set max_cycles for the entire request. Span counts decoded words.

The opt-in spi_error_seq drives UNKNOWN_CLOCK for one sample and restores idle. Its exp_chk_id names spi_chk_pkg::CHECK_ID. Use a four-state simulator for X injection. A peer can accept an invalid transfer or remain stalled. Isolate negative traffic and reset the peer before resuming normal operation. An expected ID does not suppress or confirm the assertion.

## Sequence classes

- spi_block_seq
- spi_serial_seq
- spi_dual_seq
- spi_quad_seq
- spi_octal_seq
- spi_turnaround_seq
- spi_error_seq

## Example inside a UVM task

```systemverilog
spi_block_seq s = new();
if (!s.randomize() with { count == 1; }) $fatal;
s.start(agent.sequencer);
```

## Coverage

With en_cov enabled the monitor supplies the subscriber independently of external listeners. COV-SPI-OUTCOME samples malformed and reset-aborted records. COV-SPI-MODES excludes those records and crosses valid_bits with span and each remaining field individually.

Observed fields include valid_bits. These are coverage definitions. No coverage percentage or compliance result is available.

## Source files

- [hdl/spi_checker.sv](../hdl/spi_checker.sv)
- [uvm/spi_agent.svh](../uvm/spi_agent.svh)
- [uvm/spi_coverage.svh](../uvm/spi_coverage.svh)
- [uvm/spi_driver.svh](../uvm/spi_driver.svh)
- [uvm/spi_item.svh](../uvm/spi_item.svh)
- [uvm/spi_monitor.svh](../uvm/spi_monitor.svh)
- [uvm/spi_vip_pkg.sv](../uvm/spi_vip_pkg.sv)
- [uvm/seq/spi_library.svh](../uvm/seq/spi_library.svh)


## Sequenced operations

See [multi-step UVM operations](services.md) for command fields and an example.
