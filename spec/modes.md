# SPI / QSPI / OSPI · Independent NOR address, dummy and payload phases

## Usage

Enable flash_enabled. Call define_operation(opcode,address_bytes,dummy_clocks,address_lanes,payload_lanes,program_data,base). The first command byte is serial. Address and payload use 1/2/4/8 lanes independently. Programs require WREN and wrap inside a page. Provide positive page and erase sizes.

## Integration

Supply a JESD216 basic parameter image for automatic geometry. Configure bank select and readback for 32-bit or 40-bit banked addressing. Device-specific protection and timing need part data.

Use sim/spi_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/spi_responder_if.sv](../hdl/spi_responder_if.sv)

See [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — SPI SDR/DDR and generic NOR stimulus profile. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## Phase-specific SPI rates with SFDP-derived NOR geometry

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## NOR program and erase protection with sticky status

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.
