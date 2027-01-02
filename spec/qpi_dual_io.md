# QPI and Dual I/O NOR reads

The optional W25Q128FV-style responder profile uses SDR, MSB-first addressing and clock mode 0 or 3. Enable it using `enable_quad_io()` before serving traffic. This opts into the part's enabled-QE digital behavior.

Use the [Quad Enable status profile](quad_status.md) when the test needs to exercise QE readback, writes and QPI admission explicitly.

## QPI

Use `nor_qpi_control()` with 38h to enter QPI from the single-lane command transport, and FFh to leave QPI. The controller sends the exit opcode and all QPI instruction, address and data fields over four lanes. The responder applies valid mode commands at CS release. Reset returns the VIP interfaces to single-lane instructions. Terminate any continuous read before changing QPI mode or setting read parameters.

Use C0h in `nor_qpi_control()` to select the QPI read parameters. P5:4 encode 2, 4, 6 or 8 dummy clocks, and P1:0 encode 8, 16, 32 or 64 wrap bytes. The default dummy count is two on entry in this profile. The responder retains the selected wrap length across QPI mode changes. A previous standard SPI 77h wrap length is available on entry. Program C0h after entry when a specific latency and wrap length are required.

Use `nor_qpi_read()` for 0Bh linear and 0Ch wrapped reads. Use `nor_quad_read()` with EBh for a QPI read with a mode byte and optional opcode omission on the following selection. The EBh mode byte occupies the first two configured dummy clocks. EBh is linear in QPI; 0Ch applies the configured wrap window. The existing NOR frame helper can transmit the modeled basic QPI status, write-enable/disable, page program, sector erase and chip erase instructions while the selected device is in QPI.

## Dual I/O

Call `nor_quad_read()` with BBh in Standard SPI to select the Dual I/O format. The initial opcode uses IO0. The address, mode byte and returned data use IO0 and IO1. There are no separate dummy clocks after the mode byte. Continue with A0h or finish with FFh as for a Quad I/O continuous read. The next selection of the same device omits BBh only when the preceding selection requested continuation. BBh uses linear addressing.

## QPI block erase

With `enable_quad_io()` configured and the selected device in QPI, use `nor_launch` or `spi_nor_launch_seq` with `erase_en=1`, `four_byte=0`, an empty payload and the aligned block address. Select 52h with `unit_bytes=32768` or D8h with `unit_bytes=65536`. The controller checks WEL and sends the opcode and three address bytes over IO0–IO3. A successful `nor_launch` reports frame delivery. Use `nor_wait` for BUSY and read SR1 to confirm WEL cleared after the operation.

The responder maps the wire address to its containing block, checks capacity and protection, and applies any loaded SFDP sector map before starting the erase. A rejected block erase preserves WEL so an SR1 check can detect that the command did not take effect. An incomplete opcode or address, including a partial byte at CS release, cannot start an erase. The monitor reports the observed `nor_address`, aligned `nor_erase_base` and `nor_erase_bytes` for a complete QPI block erase. These fields describe the request on the pins.

For aligned ranges with a loaded SFDP map, `plan_erase`, `erase_range` and `guarded_erase` select QPI-compatible erase types within the 24-bit address window. Use `four_byte=0`, `banked=0` and `flag_op=0` when executing in QPI. The range executor polls SR1 and advances `completed` after BUSY and WEL clear for each accepted block.

[Winbond W25Q128FV datasheet §§8.2.18–8.2.19](https://files.waveshare.com/upload/4/46/W25Q128fv.pdf#page=55)

## UVM and passive decoding

On `spi_nor_quad_io_seq` set `p_qpi_control` for 38h, FFh or C0h and provide `p_parameters` for C0h. Set `p_qpi_read` for 0Bh or 0Ch. Leave both flags clear for BBh and EBh mode-byte reads. Use `p_continue_read` for continuation on the next selection. Configure the passive monitor with `monitor_nor` and `monitor_quad_io[device]` for each participating chip select. Its frame records include `qpi`, the observed read address, an opcode-omitted flag and the effective wrap window.

The controller and passive monitor track QPI state independently per chip select. QPI state in the controller describes commands it sent; status and data still depend on the selected part and its current busy state. Runtime qualification is deferred.

[Winbond W25Q128FV datasheet, Dual I/O](https://files.waveshare.com/upload/4/46/W25Q128fv.pdf#page=41)

[Winbond W25Q128FV datasheet, QPI read parameters and transitions](https://files.waveshare.com/upload/4/46/W25Q128fv.pdf#page=73)
