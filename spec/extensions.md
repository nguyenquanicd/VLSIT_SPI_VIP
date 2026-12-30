# SPI / QSPI / OSPI · Opt-in serial NOR policy and sampled DQS training

## API

Set flash_enabled on the target and use mode 0 for byte commands. Supported opcodes are 03/0B/6B read, 02/32 program, 20 sector erase, 60/C7 erase all, 05 status, 06/04 write enable/disable, 9F identification and B7/E9 address width. Storage is sparse. A program clears bits and wraps at a page boundary. Configure sector_size, page_size, jedec_id and busy durations. For spi_dqs_if, respond to request_training with a repeated external pattern, then call receive after calibrate selects a valid tap.

## Integration limits

Supply a JESD216 basic parameter image for automatic geometry. Configure bank select and readback for 32-bit or 40-bit banked addressing. Device-specific protection and timing need part data.

Use the updated sim/spi_vip.f from the repository root with UVM compiled first. Additional standalone interfaces and modules require explicit instantiation. The default UVM agent does not automatically enable them. Run standalone tasks only while their pins have no other active driver. Provide external reset and timeout handling.

## Source map

- [hdl/spi_advanced.sv](../hdl/spi_advanced.sv)
- [hdl/spi_responder_if.sv](../hdl/spi_responder_if.sv)
- [hdl/spi_if.sv](../hdl/spi_if.sv)
- [hdl/spi_block.svh](../hdl/spi_block.svh)

## Reference and evidence

Design reference — SPI SDR/DDR and generic NOR stimulus profile. Development source only. Simulation, conformance, coverage, mutation and independent RTL qualification are NOT_RUN. Never substitute these stimulus utilities for a separately sourced RTL DUT.


## SFDP image streaming and NOR opcode remapping

See the [profile API and configuration](profiles.md). Runtime qualification is deferred.


## Independent NOR address, dummy and payload phases

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## Phase-specific SPI rates with SFDP-derived NOR geometry

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## NOR program and erase protection with sticky status

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.
