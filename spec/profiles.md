# SPI / QSPI / OSPI · SFDP image streaming and NOR opcode remapping

## Usage

Set flash_enabled and call load_sfdp with a binary image. A negative result means open failure. Read with 0x5A, three address bytes and one dummy byte in SDR mode. Map vendor command bytes to compatible operations through aliases. The queued opcode is normalized.

## Integration

Command formats, actual density and SFDP contents are part-specific. The configurable policy models memory reads and NOR programming.

Use sim/spi_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/spi_responder_if.sv](../hdl/spi_responder_if.sv)

See [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — SPI SDR/DDR and generic NOR stimulus profile. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## Independent NOR address, dummy and payload phases

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.
