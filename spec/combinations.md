# SPI / QSPI / OSPI · Phase-specific SPI rates with SFDP-derived NOR geometry

## Usage

Use transaction with ordered phase_t entries specifying lanes, ddr, read_en, lsb, dummy_edges and bytes. The mode applies across CS. Set read queue lengths in advance. In the NOR peer call load_sfdp and then apply_sfdp. A valid basic table selects density, page size when available, erase sizes and opcodes. For registered opcodes set address_ddr[opcode] and payload_ddr[opcode] separately. Unset entries inherit ddr. Match the command bit order and clock mode across peers.

## Integration

Supply a JESD216 basic parameter image for automatic geometry. Configure bank select and readback for 32-bit or 40-bit banked addressing. Device-specific protection and timing need part data.

Use sim/spi_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/spi_block.svh](../hdl/spi_block.svh)
- [hdl/spi_responder_if.sv](../hdl/spi_responder_if.sv)

See [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — SPI SDR/DDR and generic NOR stimulus profile. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## NOR program and erase protection with sticky status

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.

## Interruptible NOR operations

See [program and erase suspend, reads and resume](suspend.md).

## Nested NOR operations

See [suspended parents, bank isolation and nested writes](nesting.md).

## Sector maps

See [SFDP discovery and erase planning](sector_map.md) for mixed-region flash, configuration reads and exact erase ranges.

## NOR protection

See [register-controlled protection](protection.md) for absolute and complemented regions, masked writes and freeze behavior.

## Protection-aware erase planning

See [guarded_erase](guarded_erase.md) for strict rejection, optional skipping of locked sectors and register checks across bank boundaries.

## NOR deep power-down

See [timed sleep, release and signature reads](power.md) for the optional responder policy and nor_power controller service.

## Variable-length SPI words

See [word_stream](word_stream.md) for mixed widths, rates and directions within one CS interval. Qualification remains NOT_RUN.

## Selection trains

See [Queue SPI clock modes and mixed word and byte selections](selection_train.md). Runtime qualification remains NOT_RUN.

## Multiple chip selects

See [Route mixed SPI selections to individual devices and tag captured frames](multi_select.md). Runtime qualification remains NOT_RUN.

## Per-device NOR geometry

See [Keep SPI NOR discovery and erase geometry separate per chip select](device_geometry.md). Runtime qualification remains NOT_RUN.

## Per-selection timing

See [Schedule setup and hold timing per SPI chip selection](cs_timing.md). Runtime qualification remains NOT_RUN.

## Mixed byte and word phases

See [Combine SPI byte phases and arbitrary words under a single selection](mixed_words.md). Runtime qualification remains NOT_RUN.

## Trailing word-stream dummy edges

See [Emit released trailing SPI clock edges before chip deselection](trailing_dummy.md). Runtime qualification remains NOT_RUN.

## Stack-aware NOR resume

See [Resume selected levels of a NOR operation stack](resume_levels.md). Runtime qualification remains NOT_RUN.

## NOR Quad I/O continuous read

See [per-device Quad I/O continuation and burst wrap](quad_io_continuous.md). Runtime qualification remains NOT_RUN.
