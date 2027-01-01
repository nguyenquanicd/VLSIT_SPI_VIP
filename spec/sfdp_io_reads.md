# SFDP-driven Dual and Quad reads

Use `nor_sfdp_io_read` or `spi_nor_sfdp_io_seq` after SFDP discovery on the selected device. Select the dedicated opcode for the requested phase widths.

| Opcode | Protocol | Opcode lanes | Address lanes | Mode and data lanes |
| --- | --- | --- | --- | --- |
| 3Ch | Dual Output | 1 | 1 | 2 |
| 6Ch | Quad Output | 1 | 1 | 4 |
| BCh | Dual I/O | 1 | 2 | 2 |
| ECh | Quad I/O | 1 | 4 | 4 |

 The geometry requires both the BFPT protocol bit and the corresponding 4BAIT support bit. It takes mode clocks and wait clocks from the BFPT entry for that protocol.

The command starts with a single-lane opcode followed by a four-byte address on the listed address lanes. The caller supplies the low `lanes × mode_clocks` bits of `p_mode_pattern`. The service sends those bits MSB first, including sub-byte mode fields. It then releases the lines for the configured wait clocks and receives the requested number of bytes. Size `p_payload` in advance. The UVM command defaults mode bits to ones. Select a compatible mode value for the attached part.

For 3Ch and 6Ch, `nor_4byte_transfer` uses the discovered timing with an all-ones mode field. Use the explicit SFDP read service for another mode value. The fixed eight-clock 3Ch and 6Ch profiles remain available when 4BAIT is absent.

Enable `dedicated_4byte_opcodes` and apply the responder's own SFDP image to enable these reads. The responder releases the data pins during address, mode and wait fields, then streams from the full array address. It records the received mode bits. This profile returns linear data with an explicit opcode on every selection. Device-specific continuous-read mode values and wrap behavior require a matching device profile.

For passive decoding, set `monitor_nor` and `monitor_dedicated_4byte` and call `set_sfdp_io(device, geometry)` on the monitor configuration. The monitor records the wire address and mode field separately from returned bytes. Omit explicit phase layouts when using this automatic decoder.

[BFPT mode and wait fields and 4BAIT protocol bits](https://github.com/torvalds/linux/blob/master/drivers/mtd/spi-nor/sfdp.c)

## Basic-table Dual and Quad reads

`nor_sfdp_io_read` and `spi_nor_sfdp_io_seq` also support the standard SPI opcodes below when their protocol support bit and advertised opcode match in the Basic Flash Parameter Table. These entries do not require 4BAIT. The BFPT supplies address support, mode clocks and wait clocks.

| Opcode | Protocol | Opcode lanes | Address lanes | Mode and data lanes |
| --- | --- | --- | --- | --- |
| 3Bh | Dual Output | 1 | 1 | 2 |
| 6Bh | Quad Output | 1 | 1 | 4 |
| BBh | Dual I/O | 1 | 2 | 2 |
| EBh | Quad I/O | 1 | 4 | 4 |

The default `address_bytes=0` uses three bytes, or four when the BFPT declares a four-byte-only device. Pass `address_bytes=4` or set `p_address_bytes=4` when a dual-width device is already in its global four-byte address mode. This read service does not enter or exit that mode. With banked addressing, supply the address offset in the selected bank and set the bank before reading. Dedicated four-byte opcodes continue to use absolute addresses.

After applying the responder's SFDP image, set `bfpt_io_enabled=1` to use BFPT timing for these explicit SPI commands. The responder uses its current address mode and bank, and applies any configured Quad Enable rule. Existing custom operations and opcode-omitted continuous reads keep their own policies. The BFPT path reads linear array data and captures the mode field separately. Supply a mode pattern appropriate for an explicit read on the selected part.

For passive decoding, enable `monitor_bfpt_io` and `monitor_nor`, call `set_sfdp_io` for the selected device, and use matching initial address and optional bank settings. The monitor uses the tracked address width, captures the mode bits, skips the discovered wait clocks and reports the wire data.

[Linux SPI NOR BFPT protocol and instruction decoding](https://kunit.googlesource.com/linux/+/refs/heads/torvalds/master/drivers/mtd/spi-nor/sfdp.c)
