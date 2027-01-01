# SFDP four-byte instruction table

The NOR geometry reader fetches optional SFDP table FF84h over the existing 5Ah discovery path. It reports the raw instruction support bits in `four_byte_caps`, and preserves four-byte erase opcodes by original Basic Flash Parameter Table slot. Use `get_device_geometry(index)` to inspect the selected device's data after discovery. `supports_4byte` reports support for the implemented single-, dual-output and quad-output SDR read commands, single-lane, quad-input and Quad I/O page program commands, and erase commands listed by slot.

Set `p_dedicated_4byte=1` on `spi_erase_range_seq` to plan or execute an erase using FF84h commands and absolute addresses. Set `p_banked=0`. The planner intersects table availability with the active Sector Map Parameter Table and checks the entire range for alignment, capacity and type support before issuing any commands. It uses the largest available aligned block that fits each part of the range. With `p_execute_plan=0`, it returns the opcode and span queues without changing the flash.

Enable `dedicated_4byte_opcodes` on the responder and apply the SFDP image. The target uses its own parsed table and checks region permissions and protection before accepting a dedicated erase. With an advertised FF84h table, `nor_4byte_transfer` uses the selected device's reported support and validates dedicated erases against its map. An absent table leaves explicitly selected fixed-profile transfers available. The dedicated range planner requires FF84h. The dedicated output-read helper uses fixed-profile dummy clocks. Use [SFDP-driven I/O reads](sfdp_io_reads.md) for BCh and ECh with BFPT mode and wait timing.

Set `monitor_dedicated_4byte` and call `set_4bait_erase(device, geometry)` on the passive monitor configuration to recognize each device's advertised erase opcodes. The monitor keeps the original wire opcode and reports a zero-extended address without a bank offset.

See [four-byte Quad I/O page program](sfdp_quad_program.md) for 3Eh and its required 4BAIT capability.

[Linux SPI NOR SFDP parser and table identifiers](https://github.com/torvalds/linux/blob/master/drivers/mtd/spi-nor/sfdp.c)
