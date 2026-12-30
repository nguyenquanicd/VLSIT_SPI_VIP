# SPI / QSPI / OSPI block API

Modes 0–3, one/two/four/eight lanes, programmable word size and order, command-to-read turnaround and dummy clocks. Reference profile — SPI controller profile.

Create a spi_seq and assign transaction = spi_item::type_id::create("request") on that sequence. Set transaction.extended_mode to 1. Fill transaction.words and optional masks using push_back before starting on the active sequencer. Each entry is a 32-bit four-state value. Set the scalar options explicitly as needed. These options are independent of the original single-request fields.

Set mode to 2*CPOL+CPHA. Each word contains bits_per_word payload bits. Read_index is the first receive word and dummy is the number of intervening clock cycles. Single lane uses output DQ0 and input DQ1. Samples return in responses.

| Transaction field | Initial value |
|---|---|
| opt_mode | 0 |
| opt_lanes | 1 |
| opt_bits_per_word | 8 |
| opt_lsb_first | 0 |
| opt_read_index | '1 |
| opt_dummy | 0 |

Status 0 indicates task completion, 1 rejects an invalid option or length, 2 reports a bus or frame error, 3 reports busy or arbitration loss, and 4 reports reset or watchdog expiry. Inspect responses and words after the sequence finishes. A partial result following reset is invalid. Increase cfg.max_cycles for long transfers.

The initial single-role scope is extended below. This is an unqualified source extension. Pin samples are available through monitor.samples. They do not constitute a protocol decoder or compliance evidence.


## Updated scope

Multi-lane responder and DDR phase engine. Use exchange_phases(header,command_width,data_width,ddr,gap_edges,payload,reading) for a mode-0 SDR header followed by SDR or DDR payload. Set target turnaround and lane counts to match.

Supply a JESD216 basic parameter image for automatic geometry. Configure bank select and readback for 32-bit or 40-bit banked addressing. Device-specific protection and timing need part data. See [responder usage](responder.md).


## Extended profile

[Opt-in serial NOR policy and sampled DQS training](extensions.md). The extended profile documents optional modes beyond the baseline above. Verification is deferred.


## SFDP image streaming and NOR opcode remapping

See the [profile API and configuration](profiles.md). Runtime qualification is deferred.


## Independent NOR address, dummy and payload phases

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## Phase-specific SPI rates with SFDP-derived NOR geometry

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## NOR program and erase protection with sticky status

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.

## Interruptible NOR operations

See [program and erase suspend, reads and resume](suspend.md).

## Nested NOR operations

See [suspended parents, bank isolation and nested writes](nesting.md).

## Sector maps

See [SFDP discovery and erase planning](sector_map.md) for mixed-region flash, configuration reads and exact erase ranges.
