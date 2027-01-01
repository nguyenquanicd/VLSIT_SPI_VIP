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

## BFPT global address mode

After SFDP discovery, call `nor_set_sfdp_address_mode(mode, four_byte, polls, status)` or use `spi_nor_sfdp_address_mode_seq`. For a dual-width device, the requested direction is resolved from BFPT DWORD 16. The service prefers bare `B7h`/`E9h`, then `WREN` plus `B7h`/`E9h`, then bank-register control. The WREN path confirms WEL and ends with `WRDI`. The bank path reads `16h`, updates bit 7 through `17h` while preserving the lower bank bits, and reads back `16h`. The requested width on a fixed-width device succeeds without traffic. A direction without a supported method returns status 1. Use the separate NVCR service below for retained configuration writes.

The controller records the requested mode per chip select after a successful sequence. BFPT Dual and Quad reads use that width when `address_bytes=0`. A BAR sequence provides wire readback. `B7h` and `E9h` carry no readback field. Supply an explicit address width to the read service after changing the mode through a raw command. Reset clears the controller's tracked mode.

On a responder, apply SFDP and set `bfpt_address_control=1`. The target checks the advertised direction, exact frame length, busy state and WEL requirement. With BAR support, three-byte accesses use BAR bits 6:0 as the upper bank bits. Four-byte accesses use a full address. Use this BAR profile without a separately configured generic bank register on the same responder. Hardware reset returns a dual-width target to three-byte mode. A configured software reset uses its normal reset width.

For passive decoding, enable `monitor_nor` and call `set_sfdp_address_mode(device, geometry)` on the monitor configuration. It follows eligible B7h/E9h commands and BAR writes, including WREN or WEL observations when required, and updates its mode and bank from BAR readback. Dedicated four-byte transactions keep their explicit width.

[JESD216 BFPT DWORD 16 mode capability definitions](https://raw.githubusercontent.com/torvalds/linux/master/drivers/mtd/spi-nor/sfdp.h) · [Linux SPI NOR address mode wire procedures](https://raw.githubusercontent.com/torvalds/linux/master/drivers/mtd/spi-nor/core.c)

## BFPT extended address register

The Extended Address Register (EAR) supplies A[31:24] for a three-byte array command. Use `nor_set_sfdp_ear(mode, segment, polls, observed, status)` or `spi_nor_sfdp_ear_seq` after discovery. Select the desired 16 MiB segment, then send the array command with its three-byte offset. A zero segment returns to the lowest window. Use a global mode command first if the device is in four-byte mode. EAR changes leave the wire address width unchanged.

The controller checks the BFPT capability and capacity, polls BUSY, reads `C8h`, checks WEL after `WREN` and writes `C5h` when the segment needs to change. It issues `WRDI` and confirms the segment with `C8h`. Status 4 reports unavailable or mismatching readback. For the responder, enable `bfpt_address_control` after applying SFDP. The volatile register clears on reset. Three-byte array commands use the segment and four-byte array commands use their full wire address. The passive monitor invalidates its segment observation after a write and recovers it through `C8h` when `set_sfdp_address_mode` is configured. The same segment feeds explicit BFPT Dual/Quad reads that use ordinary address opcodes.

[JESD216F, BFPT DWORD 16 EAR semantics](https://studylib.net/doc/28330215/jedec216f) · [Micron SPI NOR register write procedure](https://mm.digikey.com/Volume0/opasdata/d220001/medias/docus/6453/MT25QU256ABA1EW7-0SIT%20TR.pdf#page=54)

## BFPT nonvolatile configuration register

On a dual-width target that advertises NVCR control in BFPT DWORD 16, use `nor_set_sfdp_nvcr_address_mode` or `spi_nor_sfdp_nvcr_seq` with `p_write=1`. The service reads `B5h` low byte first, preserves bits 15:1, checks WEL and writes the requested address bit with `B1h`. It polls BUSY and confirms both bytes of the retained value. The responder commits the write after `nvcr_program_delay` and clears WEL when accepting it. Reset discards an unfinished program and uses the last committed register value.

The JESD216F encoding uses bit 0 equal to one for four-byte mode. Some Micron parts use the inverse encoding and load the setting after power-on or reset. Set `four_byte_value=0` and `apply_on_reset=1` on the controller service for that profile, and set the matching `nvcr_four_byte_value`, `nvcr_apply_on_reset` and initial `bfpt_nvcr` on the responder. Enable `bfpt_address_control` after applying SFDP. For a profile that applies the value upon program completion, set `apply_on_reset=0` on both endpoints.

For a reset-latched profile, perform the part's reset sequence before using the new width. After discovery, `nor_read_sfdp_nvcr` with `adopt_reset_width=1` records the loaded width for BFPT Dual and Quad reads. Use `set_sfdp_address_mode` with the same bit polarity and activation policy in the passive monitor. It retains the width observed through `B5h` for subsequent resets and follows programming readback for an immediately applied profile. Configure the existing software-reset observer when monitoring `66h`/`99h`.

[JESD216F, BFPT DWORD 16 NVCR encoding](https://studylib.net/doc/28330215/jedec216f) · [Micron MT25QL256 NVCR definition and reset load](https://mm.digikey.com/Volume0/opasdata/d220001/medias/docus/6407/MT25QL256ABA1EW9-0SIT-TR-DS.pdf#page=24) · [Micron register byte order and write sequence](https://mm.digikey.com/Volume0/opasdata/d220001/medias/docus/6453/MT25QU256ABA1EW7-0SIT%20TR.pdf#page=54)
