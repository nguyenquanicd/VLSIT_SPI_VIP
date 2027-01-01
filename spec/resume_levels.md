# Resume selected levels of a NOR operation stack

Use nor_resume_levels with the configured resume, depth and flag opcodes. The command is for the VIP profile that exposes stack depth and launch count. It validates readiness, the foreground suspend status and available depth before issuing a resume. Each resume must retire one level, leave the launch count unchanged and expose either a suspended parent or an idle device at depth zero.

```systemverilog
import spi_vip_pkg::*;

task automatic retire_one(spi_agent agent);
  spi_nor_control_seq seq=new();
  seq.command.p_action=3;
  seq.command.p_resume_op=8'h7a;
  seq.command.p_depth_op=8'h7c;
  seq.command.p_flag_op=8'h70;
  seq.command.p_polls=4096;
  seq.command.p_resume_levels=1;
  seq.start(agent.sequencer);
endtask
```

A positive p_resume_levels selects the stack-aware service. Zero selects the legacy p_action behavior. Request fewer levels than are present to leave the remaining parent suspended. The responder resumes each operation at its captured array address. The sequence does not change the active bank. Serialize access to this flash device while the command runs.

p_completed_levels counts confirmed retirements. p_remaining_depth records the last confirmed depth. p_flags carries the last flag sample. Status 3 is a poll timeout, 4 indicates an unknown status sample, 5 reports sticky array errors, and 6 indicates an unexpected stack transition or foreground state. A timed-out level may still be running. Check the device state before retrying.

The depth and launch counter are profile extensions. Actual device suspend, resume and status opcodes vary. For an example see [Infineon erase and program resume](https://www.infineon.com/assets/row/public/documents/10/49/infineon-cyrs17b512-512-mb-64-mb-serial-nor-flash-spi-qspi-3-datasheet-en.pdf#page=95).

Runtime qualification remains NOT_RUN.
