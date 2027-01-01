# Unreleased

Added BFPT-derived mode and wait timing for dedicated four-byte Dual Output and Quad Output reads.

Added 4BAIT-driven four-byte Quad I/O Page Program (3Eh) to controller, responder and monitor paths.

Initial unverified initiator and pin monitor preview.

## Unreleased block API

Modes 0–3, one/two/four/eight lanes, programmable word size and order, command-to-read turnaround and dummy clocks. Verification deferred.


## Responder extension

Configurable SPI target, opcode dispatch, multi-lane turnaround, dummy edges and optional double-edge transfers. [Integration and limitations](spec/responder.md). Verification deferred.


## Unreleased extended profile

Opt-in serial NOR policy and sampled DQS training. See [integration notes](spec/extensions.md).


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


## Phase completion and bit tails

With a configured phase list, missing phases and extra sampled data mark the transaction malformed. For unphased bit-oriented transfers set allow_partial_byte to accept a short final byte. valid_bits counts meaningful data bits. An unknown clock during chip selection is malformed.

Runtime qualification remains deferred.


## Opcode-specific payloads

In generic mode a normal response is selected at CS assertion. The first received byte selects an optional override starting at byte index one. Include the opcode slot in the override. With blocking_reply enabled preload the initial response too. Flash mode uses the built-in operation table independently.

See [response policy and reset behavior](spec/responder.md).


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

## NOR Quad I/O continuous reads

Added EBh, E7h and E3h mode-byte reads, continuous opcode omission, 77h burst wrap, per-device controller and passive state, and UVM sequence support. [Integration](spec/quad_io_continuous.md). Runtime qualification deferred.

## NOR QPI and Dual I/O

Added 38h and FFh mode transitions, C0h read parameters, 0Bh and 0Ch QPI reads, EBh opcode omission in QPI, and BBh Dual I/O continuous read. [Integration](spec/qpi_dual_io.md). Runtime qualification deferred.

## Dedicated four-byte SPI NOR instructions

Add fixed 32-bit address read, program and erase commands across host, responder and monitor. See [dedicated four-byte instructions](spec/dedicated_4byte.md).

## SFDP 4BAIT discovery

Read the dedicated-address instruction table, preserve per-slot erase opcodes and apply sector map constraints to planning and execution. See [SFDP 4BAIT](spec/sfdp_4bait.md).

## SFDP Dual and Quad I/O timing

Use BFPT mode and wait clocks for dedicated four-byte BCh and ECh reads. See [SFDP I/O reads](spec/sfdp_io_reads.md).
