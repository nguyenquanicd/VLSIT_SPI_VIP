# Dedicated four-byte SPI NOR instructions

Enable `dedicated_4byte_opcodes` on an SDR, MSB-first flash responder in SPI mode 0 or 3. These instructions send a 32-bit address in the command frame. They use an absolute array address, ignore the bank register and preserve the existing global three-/four-byte addressing mode. Exit QPI and continuous-read mode before sending them. The profile uses the following Winbond-compatible instruction forms.

| Opcode | Operation | Payload lanes | Dummy clocks |
| --- | --- | --- | --- |
| 13h | Read | 1 | 0 |
| 0Ch | Fast read | 1 | 8 |
| 3Ch | Dual output read | 2 | 8 |
| 6Ch | Quad output read | 4 | 8 |
| 12h | Page program | 1 | 0 |
| 34h | Quad input page program | 4 | 0 |
| 21h | 4 KiB sector erase | — | 0 |
| DCh | 64 KiB block erase | — | 0 |

Use `nor_4byte_transfer` or `spi_nor_4byte_seq`. For reads, size the payload queue to the requested byte count. For programs, supply one page segment. For erases, supply an empty queue and an aligned address. Programs and erases check WEL and poll for completion. Set `p_flag_op` to check the responder's sticky program and erase errors, and clear those flags before starting. A flag opcode of zero skips that check. As with the ordinary commands, the responder applies protection and suspend policy to the addressed array region.

When SFDP geometry is active, an erase must match its corresponding basic-table erase type and region. Use [SFDP 4BAIT](sfdp_4bait.md) to discover supported commands and plan erases using the device's advertised opcodes. For the passive monitor set `monitor_nor` and `monitor_dedicated_4byte` and leave the explicit phase plan empty. It records the full wire address in `nor_address` without adding a bank offset.

[Winbond W25Q256JV datasheet, instruction set and dedicated four-byte commands](https://www.mouser.com/catalog/specsheets/Winbond%20Electronics%20Corporation_08-25-2025_W25Q256JV.pdf)
