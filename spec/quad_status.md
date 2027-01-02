# SPI NOR Quad Enable status

The optional Winbond-style Quad Enable profile models bit 1 of Status Register 2 (SR2). Set `flash_enabled` and call `enable_quad_status(default_qe, nv_delay, volatile_delay)` before starting the responder. This enables the Quad I/O and QPI instruction profiles and sets both the initial volatile image and its retained backing value. The defaults are QE clear, a 1 ms nonvolatile write and a 100 ns volatile refresh. Use SDR, MSB first and clock mode 0 or 3.

Reserve 35h, 31h and 50h for the profile. Move the optional clear-flags opcode away from its default 50h before enabling this profile. If using the generic protection policy on the same responder, assign it a distinct opcode pair. The profile exposes QE in SR2 and optionally SUS with [Winbond suspend and resume](suspend.md#winbond-suspend-and-resume-in-spi-and-qpi). The remaining SR2 fields read zero.

~~~systemverilog
peer.flash_enabled=1;
peer.clear_flags_opcode=8'h30;
if(!peer.enable_quad_status(0,1ms,100ns))
  $fatal(1,"Unable to configure NOR Quad Enable");
~~~

| Wire instruction | Behavior |
| --- | --- |
| 35h | Reads SR2 in SPI or QPI, including while a nonvolatile write is busy. |
| 06h then 31h | Writes QE to the retained value and live image. SR1 BUSY is set during the configured write. WEL clears on completion. |
| 50h then 31h | Refreshes the live QE without setting WEL or BUSY. The retained value is unaffected. |

The responder rejects QE writes in QPI, during an array operation or suspend, or without a write-enable latch. Responder packet `code[12]` flags a rejected QE operation or a Quad instruction attempted while QE was clear at chip selection. The gate covers Quad Output, Quad Page Program, Quad I/O, Quad identification, burst wrap and QPI entry. Standard SPI and Dual I/O remain available. The responder releases its output pins for rejected Quad instructions. Reset exits QPI and reloads the retained QE value. A pending write that has yet to complete is discarded.

Call `nor_read_quad_status` for a raw SR2 read. Call `nor_set_qe` or use `spi_nor_quad_status_seq` with `p_write=1` to update QE with wire readback. The controller merges QE with the current SR2 byte. Configure the poll count, watchdog and volatile refresh delay for the selected part. The final SR2 output contains the sampled value. Status 3 reports exhaustion of the busy poll budget and status 4 reports unknown status or a QE mismatch.

For checked QPI entry, set `p_check_qe=1` on `spi_nor_quad_io_seq`, or pass the trailing `check_qe` argument to `nor_qpi_control`. The controller reads SR1 and SR2 in SPI before issuing 38h. For passive observation, also set `monitor_nor_qe[device]` and `monitor_quad_io[device]` with `monitor_nor` enabled. The monitor reports `nor_sr2` and `nor_sr2_valid` from 35h frames. Its QPI decoder requires a known QE readback of 1 before 38h. Without this profile the existing Quad setup continues to assume QE is already enabled.

The profile models digital QE behavior. SR2 protection and lock bits, alternate encodings and physical pin functions require separate part configuration. Runtime qualification remains NOT_RUN.

[Winbond W25Q128FV datasheet, QE definition and status instructions](https://files.waveshare.com/upload/4/46/W25Q128fv.pdf#page=20)

## SFDP Quad Enable Requirements

After SFDP discovery, use `nor_set_sfdp_qe` or `spi_nor_sfdp_qe_seq` to select the nonvolatile Quad Enable procedure from BFPT DWORD 15. The controller preserves other status bits, checks WEL and polls BUSY. On encodings with a read command it confirms the QE bit after the update. An absent DWORD 15 or reserved encoding returns status 1 before traffic. A device advertising `000b` needs no write.

| BFPT QER | QE bit | Read used for QE | Write |
| --- | --- | --- | --- |
| 000b | None | None | None |
| 001b | SR2 bit 1 | No SR2 read specified | 01h with SR1 and SR2 |
| 010b | SR1 bit 6 | 05h | 01h with SR1 |
| 011b | SR2 bit 7 | 3Fh | 3Eh with SR2 |
| 100b | SR2 bit 1 | No SR2 read specified | 01h with SR1 and SR2 |
| 101b | SR2 bit 1 | 35h | 01h with SR1 and SR2 |
| 110b | SR2 bit 1 | 35h | 31h with SR2 |

For `001b` and `100b`, supply the current SR2 image as `sr2_shadow` or `p_sr2_shadow`. The controller can confirm that WEL cleared after the write, and `observed_qe` remains unknown because this procedure has no SR2 readback. For readable profiles, status 4 includes an unknown status or a QE mismatch. This service uses one controller grant for the read-modify-write operation.

On the responder, call `enable_bfpt_quad_status(sr1, sr2, sr3, write_delay)` after applying its SFDP image. The configured fields seed the nonvolatile status image. BUSY and WEL in SR1 come from the live device state. The responder commits status writes after `write_delay`. Reset cancels unfinished writes and reloads the retained QE state. A one-byte write to 01h clears SR2 in the `001b` profile and preserves it in `100b`. Encoding `110b` also exposes SR3 through 15h. Select the BFPT or Winbond-style status profile per responder, and use a geometry without conflicting status and array opcodes.

Call `set_sfdp_qer(device, geometry)` on the passive monitor configuration to derive QE observations from the advertised read opcode and mask. Readable SR2 paths populate `nor_sr2` and `nor_sr2_valid`. A status write invalidates the previous QE observation until the next readable status sample.

[JESD216 QER encoding reference in Linux SPI NOR](https://raw.githubusercontent.com/torvalds/linux/master/drivers/mtd/spi-nor/sfdp.h)
