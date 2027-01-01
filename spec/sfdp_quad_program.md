# SFDP four-byte Quad I/O page program

The SPI NOR geometry recognizes 4BAIT DWORD 1 bit 8 for 3Eh Quad I/O Page Program. The controller sends the opcode on one line and sends the four-byte address and program data on four lines. There are no dummy cycles. The address is absolute and does not use the bank register.

Run SFDP discovery, then use `nor_4byte_transfer` or `spi_nor_4byte_seq` with opcode 3Eh, the discovered page size and a payload within one page and device capacity. The controller checks write enable and polls for completion using the existing four-byte service. Use SPI mode 0 or 3, SDR and MSB first. Configure any part-specific Quad Enable prerequisites before programming. The command requires the advertised 4BAIT bit.

The responder must enable `dedicated_4byte_opcodes` and load a matching SFDP image. The command uses the existing page program, suspend and protection semantics. The target keeps its output drivers released for the address and payload phases. On the passive monitor set `monitor_nor`, set `monitor_dedicated_4byte` and call `set_sfdp_io` with the geometry for that chip select. The passive decoder then captures the address and data on all four lines. A device without bit 8 can use 3Eh for a different configured instruction.

[Linux SPI NOR 4BAIT capability mapping](https://github.com/torvalds/linux/blob/master/drivers/mtd/spi-nor/sfdp.c) and [four-byte opcode definitions](https://github.com/torvalds/linux/blob/master/include/linux/mtd/spi-nor.h).

Runtime qualification remains NOT_RUN.
