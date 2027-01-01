# SPI NOR identification profiles

The optional NOR identification profile adds the Winbond W25Q128FW-style identification commands shown below. Use SDR, MSB first and SPI mode 0 or 3. Keep the device out of opcode-omitting continuous read during these commands.

| Opcode | Instruction transport | Fields before the response | Response |
| --- | --- | --- | --- |
| 90h | One-lane SPI | Three zero address bytes on one lane | Manufacturer ID and device ID on one lane |
| 92h | One-lane SPI | Three zero address bytes and an Fxh mode byte on two lanes | Manufacturer ID and device ID on two lanes |
| 94h | One-lane SPI | Three zero address bytes and an Fxh mode byte on four lanes, then four dummy clocks | Manufacturer ID and device ID on four lanes |
| 4Bh | One-lane SPI | 32 dummy clocks | Eight-byte unique ID on one lane |
| 9Fh | One-lane SPI or four-lane QPI | No address or dummy clocks | Three-byte JEDEC ID on the selected command width |

## Controller

Use `spi_nor_identity_seq` or `nor_read_identity(mode, opcode, identity, length, status)`. The controller uses the tracked wire mode of the selected chip. It sends an FFh mode byte for the Dual and Quad variants. The result packs bytes in wire order, with the first byte most significant within the returned `length` bytes. Unused high bits are zero. Status 1 covers unsupported framing or selection, and status 2 covers unknown read samples. Check the inherited UVM completion status after a reset or driver watchdog.

~~~systemverilog
spi_nor_identity_seq identify=new();
identify.command.p_opcode=8'h4b;
identify.start(agent.sequencer);
if(identify.command.p_status==0)
  $display("NOR unique ID %016h",identify.command.p_identity);
~~~

## Responder and passive monitor

Set `flash_enabled=1` and call `enable_nor_identification(unique_id, legacy_device_id)` before `serve()`. The unique ID is supplied by the bench. The manufacturer byte comes from the high byte of `jedec_id`. The manufacturer and device bytes continue alternating during extended reads for 90h, 92h and 94h. The responder releases the output lanes through address, mode and dummy intervals, and drives only the configured response lanes during valid reads. The profile assumes the part supports the selected Dual or Quad instruction. QPI still requires the existing QPI configuration. The existing bare SPI 9Fh command remains available without the optional profile.

For passive decoding, set `cfg.monitor_nor=1` and `cfg.monitor_nor_identity[device]=1` and leave explicit phase layouts empty. Enable the existing Quad I/O monitor profile for devices that can enter QPI. Inspect `nor_identity` and `nor_identity_length`. The monitor consumes the dummy intervals and flags incomplete, malformed or unknown responses. It reports the first complete ID for the selection.

Runtime qualification remains NOT_RUN.

[Winbond W25Q128FW datasheet, figures 39–43](https://media.digikey.com/pdf/Data%20Sheets/Winbond%20PDFs/W25Q128FW_Rev.K_May18%2C2017.pdf#page=66)
