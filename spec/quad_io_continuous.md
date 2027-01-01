# SPI NOR Quad I/O continuous read

This optional digital profile follows the Winbond W25Q128FV Standard SPI instruction framing. Set `flash_enabled` and call `enable_quad_io()` on the responder before `serve()`. The profile models a Quad-enabled device in SDR clock mode 0 or 3, with MSB-first input and a 24-bit address. The command byte travels on IO0 and the address, mode and returned data use four lanes.

| Command | Address alignment | Dummy clocks after mode byte | Burst wrap |
| --- | --- | --- | --- |
| EBh, Fast Read Quad I/O | Byte | 4 | Optional |
| E7h, Word Read Quad I/O | 2 bytes | 2 | Optional |
| E3h, Octal Word Read Quad I/O | 16 bytes | 0 | Linear |

Call `nor_quad_read` with the chosen opcode, address, continuation flag and pre-sized read queue. The command transmits mode byte A0h to continue or FFh to end continuous mode after that selection. A continued selection of the same device starts with the address and omits the instruction byte. Use the same opcode on further commandless reads until completing a read with continuation cleared. Controller state is per selected device. The responder remembers its active opcode across chip deselections and clears it on reset. Generic transfers on that device should resume after leaving continuous mode.

Call `nor_quad_wrap` with 8, 16, 32 or 64 bytes to send 77h and set the wrap window. Pass zero to disable wrapping. End continuous mode before issuing this command. A wrapped read starts at the requested byte and cycles within the naturally aligned window containing that byte. Wrap settings persist across ordinary selections and reset to disabled.

The responder releases DQ through the instruction, address, mode and dummy phases of a Quad read, then drives the four data lanes. An incomplete or invalid address/mode sequence sets packet code bit 9. The responder exposes the effective command, an opcode-omitted flag and returned bytes. It retains the synthetic instruction at the start of its packet for commandless reads. This optional profile uses the existing sparse NOR storage and suspended-range read policy.

Use `spi_nor_quad_io_seq` on the controller agent. For passive automatic decoding set `monitor_nor` and `monitor_quad_io[device_index]` in `spi_cfg`, and use the matching `monitor_mode`. The monitor tracks the read opcode and wrap window per chip select, reports the read address and wrap length, and keeps a synthetic instruction byte in `words` for commandless reads. `valid_bits` counts the actual transferred bits, excluding dummy edges. The responder profile is for Standard SPI with Quad I/O phases. The profile covers single-lane instructions and Quad I/O address and data phases.

See [QPI and Dual I/O](qpi_dual_io.md) for alternate instruction and data transport. Runtime qualification is deferred.

[Winbond W25Q128FV datasheet, Quad I/O read and burst wrap](https://files.waveshare.com/upload/4/46/W25Q128fv.pdf#page=43)
