# SPI / QSPI / OSPI · NOR program and erase protection with sticky status

## Usage

Set protection_unit before using protect(start_addr,last_addr,enabled). The inclusive interval maps to protection units. Locked pages and erase regions reject mutations and set sticky flags. A protected unit prevents chip erase. Read ready, erase error and program error at bits 7, 5 and 4 using flag_status_opcode. clear_flags_opcode clears the sticky errors.

## Integration

Default status and clear opcodes are 70h and 50h. Configure them for the part and avoid collisions with registered commands.

Use sim/spi_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/spi_responder_if.sv](../hdl/spi_responder_if.sv)

See [combined transfers](combinations.md), [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — SPI SDR/DDR and generic NOR stimulus profile. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.

## Interruptible NOR operations

See [program and erase suspend, reads and resume](suspend.md).

## Nested NOR operations

See [suspended parents, bank isolation and nested writes](nesting.md).

## Sector maps

See [SFDP discovery and erase planning](sector_map.md) for mixed-region flash, configuration reads and exact erase ranges.

## NOR protection

See [register-controlled protection](protection.md) for absolute and complemented regions, masked writes and freeze behavior.

## Multiple chip selects

See [Route mixed SPI selections to individual devices and tag captured frames](multi_select.md). Runtime qualification remains NOT_RUN.
