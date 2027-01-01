# SPI NOR software reset

This optional NOR profile models the two-instruction reset sequence used by the Winbond W25Q128FW. Use SDR, MSB-first framing in SPI mode 0 or 3. Each instruction occupies a separate CS assertion. Enable Reset (66h) arms the next command on the selected part. Reset Device (99h) must be the next complete instruction. An intervening frame or partial instruction disarms the latch. On a QPI part, both instructions use four command lanes. End opcode-omitting continuous read mode before sending them.

## Controller

Start `spi_nor_reset_seq` or call `nor_soft_reset` while the caller owns the selected link. The controller uses the selected device's tracked SPI or QPI mode, sends 66h and 99h with the configured CS-high gap, and waits for recovery. Set `p_select_gap` and `p_recovery` to match the part. Defaults are 50 ns and 30 µs. The controller clears the selected device's cached QPI settings and SFDP geometry after sending the pair. Repeat SFDP discovery if the next operation needs a geometry cache. The return status reports transfer completion; the two instructions have no wire acknowledgement.

## Responder

Set `flash_enabled=1` and call `enable_nor_reset(recovery, default_four_byte)` before `serve()`. The opcodes must be free in the active profile. The 99h command clears the WEL, bank, QPI, wrap, continuous-read, protection configuration and error flags and returns to the configured default address mode. A three-byte-only or four-byte-only SFDP geometry takes precedence over the default parameter. The responder cancels active, suspended and parked array operations that have not committed. Existing committed array bytes and the configured SFDP image are retained. The model does not simulate partially programmed or erased cells.

Reset is accepted while array work is busy if the part is awake. Deep power-down still requires the configured release command. During the reset recovery interval the responder ignores new selections and releases its output drivers. Frame code bit 10 marks an invalid, unarmed or recovery-blocked reset operation on the responder.

## Passive monitor

Set `monitor_nor=1` and call `cfg.set_nor_reset(device, recovery, default_four_byte)` for each monitored flash. Configure the existing per-device Quad I/O decoder for a QPI peer. With automatic NOR decoding, the monitor reports `nor_reset_enable_seen`, `nor_reset_sequence` and `nor_reset_ignored`. It clears inferred QPI, continuous-read and bank state only for the device whose valid pair was observed and adopts that device's configured default address width. Complete B7h and E9h frames update the inferred width on the same device. These observations reconstruct wire requests. They cannot establish internal completion or identify a reset blocked by a device-specific policy.

Runtime qualification remains NOT_RUN.

[Winbond W25Q128FW datasheet, Enable Reset and Reset Device](https://media.digikey.com/pdf/Data%20Sheets/Winbond%20PDFs/W25Q128FW_Rev.K_May18%2C2017.pdf#page=80)
