# SPI / QSPI / OSPI · spi_vip

**Development preview · NOT_RUN · no approved gates**

Modes 0–3, one/two/four/eight lanes, programmable word size and order, command-to-read turnaround and dummy clocks. See [current limits](spec/responder.md).

[Draft contract](spec/spi_vip_spec.md) · [Interface and transfer task](hdl/spi_if.sv) · [Active example](examples/quickstart/spi_quickstart.sv) · [Passive example](examples/passive/spi_passive.sv)

Compile UVM first and expose its macro headers. From this root use sim/quickstart.f or sim/passive.f. From an external directory use `python /path/to/sim/run.py quickstart vlog -sv +incdir+/path/to/uvm/src` with UVM mapped. Instantiate spi_if(clk,rst_n) in your top, connect the peer pins, create the example environment in your test and set its virtual interface using the vif key. The active example issues one default request. The passive environment relies on the enclosing test for phase duration.

The sample stream is agent.monitor.samples. The item test checks constructor defaults only. No simulation, interoperability, coverage closure or release claim.

[Checker](hdl/spi_checker.sv) · [Preview configuration](spec/vip_config.json) · [Parent catalog](https://github.com/nguyenquanicd/VLSIT_OPEN_VIP_CORE)

The preview configuration documents the source interface. It has not been approved as a flow input. The self-test covers item construction only. The shared base snapshot comes from VLSIT_ASIC_VIP_DESIGN_AI_FLOW d27f1da35e6d.

## Extended transfers

[Block API, protocol options and limitations](spec/block_api.md) · Development source, verification deferred.


## Responder extension

Configurable SPI target, opcode dispatch, multi-lane turnaround, dummy edges and optional double-edge transfers. [Integration and limitations](spec/responder.md). Verification deferred.


Use exchange_phases(header,command_width,data_width,ddr,gap_edges,payload,reading) for a mode-0 SDR header followed by SDR or DDR payload. Set target turnaround and lane counts to match.

**Current limits** — Supply a JESD216 basic parameter image for automatic geometry. Configure bank select and readback for 32-bit or 40-bit banked addressing. Device-specific protection and timing need part data.


## Extended profile

[Opt-in serial NOR policy and sampled DQS training](spec/extensions.md). The extended profile documents optional modes beyond the baseline above. Verification is deferred.


## SFDP image streaming and NOR opcode remapping

See the [profile API and configuration](spec/profiles.md). Runtime qualification is deferred.


## Independent NOR address, dummy and payload phases

See the [advanced mode API and configuration](spec/modes.md). Runtime qualification is deferred.


## Phase-specific SPI rates with SFDP-derived NOR geometry

See the [combined mode API](spec/combinations.md). Runtime qualification is deferred.


## NOR program and erase protection with sticky status

See the [peer and monitor API](spec/peer_modes.md). Runtime qualification is deferred.


## Chip-select frames with per-phase formats

See the [decoded transfer API](spec/monitor.md). Clone any published transaction before retaining or modifying it. Runtime qualification is deferred.


## Constrained stimulus and functional coverage

See [sequence classes and monitor coverage](spec/stimulus.md). Runtime qualification remains deferred.


## Sequenced operations

See [multi-step UVM operations](spec/services.md) for command fields and an example.


## SPI mixed-rate phase plans

See [timing, ownership and UVM example](spec/serial_timing.md).


## Banked NOR

See [bank selection, transfer splitting and passive decoding](spec/banks.md).

## Interruptible NOR operations

See [program and erase suspend, reads and resume](spec/suspend.md).

## Nested NOR operations

See [suspended parents, bank isolation and nested writes](spec/nesting.md).

## Sector maps

See [SFDP discovery and erase planning](spec/sector_map.md) for mixed-region flash, configuration reads and exact erase ranges.

## NOR protection

See [register-controlled protection](spec/protection.md) for absolute and complemented regions, masked writes and freeze behavior.

## Protection-aware erase planning

See [guarded_erase](spec/guarded_erase.md) for strict rejection, optional skipping of locked sectors and register checks across bank boundaries.

## Base pin checks

See the [property inventory](spec/pin_checks.md) for strict_pins configuration, signal assumptions and runtime status.

## NOR deep power-down

See [timed sleep, release and signature reads](spec/power.md) for the optional responder policy and nor_power controller service.

## Variable-length SPI words

See [word_stream](spec/word_stream.md) for mixed widths, rates and directions within one CS interval. Qualification remains NOT_RUN.

## SPI word plans

Use [post_words and set_words](spec/word_stream.md#responder-and-passive-monitor) for non-byte-aligned words, serial duplex and shared DQ0 reads. Byte and word plans share a FIFO. Use the posting tasks to access the updated mailbox. Runtime qualification remains NOT_RUN.

## Selection trains

See [Queue SPI clock modes and mixed word and byte selections](spec/selection_train.md). Runtime qualification remains NOT_RUN.

## Multiple chip selects

See [Route mixed SPI selections to individual devices and tag captured frames](spec/multi_select.md). Runtime qualification remains NOT_RUN.

## Per-device NOR geometry

See [Keep SPI NOR discovery and erase geometry separate per chip select](spec/device_geometry.md). Runtime qualification remains NOT_RUN.

## Per-selection timing

See [Schedule setup and hold timing per SPI chip selection](spec/cs_timing.md). Runtime qualification remains NOT_RUN.

## Mixed byte and word phases

See [Combine SPI byte phases and arbitrary words under a single selection](spec/mixed_words.md). Runtime qualification remains NOT_RUN.

## Trailing word-stream dummy edges

See [Emit released trailing SPI clock edges before chip deselection](spec/trailing_dummy.md). Runtime qualification remains NOT_RUN.

## Stack-aware NOR resume

See [Resume selected levels of a NOR operation stack](spec/resume_levels.md). Runtime qualification remains NOT_RUN.
