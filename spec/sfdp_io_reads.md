# SFDP-driven four-byte Dual and Quad I/O reads

Use `nor_sfdp_io_read` or `spi_nor_sfdp_io_seq` after SFDP discovery on the selected device. Set opcode BCh for 1-2-2 Dual I/O or ECh for 1-4-4 Quad I/O. The geometry requires both the BFPT protocol bit and the corresponding 4BAIT support bit. It takes mode clocks and wait clocks from the BFPT entry for that protocol.

The command starts with a single-lane opcode followed by a four-byte address on two or four lanes. The caller supplies the low `lanes × mode_clocks` bits of `p_mode_pattern`. The service sends those bits MSB first, including sub-byte mode fields. It then releases the lines for the configured wait clocks and receives the requested number of bytes. Size `p_payload` in advance. The UVM command defaults mode bits to ones. Select a compatible mode value for the attached part.

Enable `dedicated_4byte_opcodes` and apply the responder's own SFDP image to enable these reads. The responder releases the data pins during address, mode and wait fields, then streams from the full array address. It records the received mode bits. This profile returns linear data with an explicit opcode on every selection. Device-specific continuous-read mode values and wrap behavior require a matching device profile.

For passive decoding, set `monitor_nor` and `monitor_dedicated_4byte` and call `set_sfdp_io(device, geometry)` on the monitor configuration. The monitor records the wire address and mode field separately from returned bytes. Omit explicit phase layouts when using this automatic decoder.

[BFPT mode and wait fields and 4BAIT protocol bits](https://github.com/torvalds/linux/blob/master/drivers/mtd/spi-nor/sfdp.c)
