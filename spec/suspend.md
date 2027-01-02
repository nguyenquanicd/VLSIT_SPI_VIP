# Interruptible NOR operations

Enable flash_enabled and suspend_enabled before running the responder. Set program_ns and erase_ns to nonnegative durations in nanoseconds. Leave enough time to transmit a suspend command before completion. The default policy with suspend_enabled clear still updates the array at chip select release. The following configurable stimulus profile assumes SDR commands and MSB-first bit order. Match opcode assignments and timing to the actual device.

~~~systemverilog
  import spi_vip_pkg::*;
  task automatic interrupt_program(spi_agent agent,virtual spi_responder_if peer);
    spi_nor_launch_seq launch=new();
    spi_nor_control_seq ctrl=new();
    peer.flash_enabled=1; peer.suspend_enabled=1;
    peer.program_ns=100000; peer.four_byte=0;
    launch.command.p_address=24'h001000;
    launch.command.p_unit_bytes=256; launch.command.p_polls=32;
    launch.command.p_payload='{8'h33,8'h44};
    ctrl.command.p_pause_op=8'h75; ctrl.command.p_resume_op=8'h7a;
    ctrl.command.p_flag_op=8'h70; ctrl.command.p_polls=1024;
    launch.start(agent.sequencer);
    if(launch.command.status) return;
    ctrl.command.p_action=1;
    ctrl.start(agent.sequencer);
    if(ctrl.command.status) return;
    // Schedule reads outside the parked page here.
    ctrl.command.p_action=3;
    ctrl.start(agent.sequencer);
  endtask
~~~

## Controller sequence

1. Use nor_launch or spi_nor_launch_seq on the active bank. Set four_byte to match the device. For program, supply one page fragment and set unit_bytes to page size. For erase, set erase_en, erase_op, unit_bytes to the erase granularity and supply an aligned address and an empty payload. The task checks WEL and sends the frame. A successful launch indicates frame delivery only.
2. Use nor_control or spi_nor_control_seq. Action 0 reads the flag register. Action 1 sends suspend and waits for a suspension flag. Action 2 sends resume and waits for the suspension flags to clear. Action 3 sends resume and waits for completion. Use a positive poll limit. Allow enough time in the outer watchdog.
3. Between suspend and resume, issue reads outside the suspended range. Bank changes are allowed. The deferred operation retains its original absolute address. The selected bank stays active after resume.

## Responder behavior

The default policy stages one program or erase at a time. Program uses bitwise AND, including repeated writes to a wrapped page. Erase covers the selected block or the entire sparse array. Suspend saves the remaining interval and clears the busy indication. Resume continues that interval. The responder commits at the first reference clock or flash access at or after the deadline. Reset cancels an uncommitted operation. This is a deterministic simulation policy for reset during programming.

While suspended, reads of the affected page or erase region return FFh. Other storage is readable. By default a second program or erase is rejected and sets its sticky error. Protection is evaluated at launch. Use separate noncolliding opcodes for the bank register, operations, aliases, flags, suspend and resume. Defaults are 75h for suspend and 7Ah for resume. Configure suspend_opcode and resume_opcode on the responder and the corresponding pause_op and resume_op on the source.

## Flags and errors

The default flag command is 70h. Bit 7 means ready, bit 6 erase suspended, bit 5 erase error, bit 4 program error and bit 2 program suspended. Polling only the busy bit on 05h cannot distinguish idle from suspended. Clear stale errors with clear_flags_opcode (default 50h) before starting. Raw flags are available in p_flags.

Status 1 indicates invalid input, 3 poll timeout, 4 an invalid status sample or WEL failure and 5 a sticky error. If suspend arrives too late the operation may already have committed. Inspect the flags before deciding whether to retry. Increase operation_limit to allow disjoint nested writes during suspension.

## Winbond suspend and resume in SPI and QPI

Enable `enable_quad_status` and call `configure_winbond_suspend(suspend_latency, resume_latency, resuspend_min)` before serving the responder. The defaults are 20 µs from the suspend command to BUSY clearing, 200 ns from resume to BUSY assertion, and 20 µs between resume and acceptance of another suspend. Use 75h and 7Ah as the suspend and resume opcodes. This policy makes SR2 bit 7 report SUS and SR1 bit 0 report BUSY. It preserves the paused operation's remaining time and ignores 75h during Chip Erase. Retain the usual SPI/QPI mode selection and finish any opcode-omitting read before issuing these commands.

Call `nor_winbond_suspend(mode, action, polls, sr2, status, resume_guard)` or set `p_winbond_status=1` on `spi_nor_control_seq`. In this mode `p_flags` carries raw SR2. The controller uses the selected device's instruction width, including four-lane 05h, 35h, 75h and 7Ah in QPI. The passive monitor with `monitor_nor_qe[device]` observes the control frames and publishes the decoded SR2 including SUS.

| Action | Completion condition |
| --- | --- |
| 0 | One valid SR2 sample |
| 1 | Suspend issued, SUS is 1 and BUSY is 0 |
| 2 | Resume issued from a suspended state and SUS is 0 |
| 3 | Resume issued, the resume guard elapsed, SUS is 0 and BUSY is 0 |

Use a poll budget that covers the relevant timing. The resume guard defaults to 200 ns so a low BUSY before the resumed operation starts does not count as completion. Status 6 indicates a resume request without an observed suspended operation. The Winbond SR2 exposes a single SUS bit. The generic flag and depth-register services support multi-level operation tracking.

[Winbond W25Q128FV datasheet §§8.2.21–8.2.22](https://files.waveshare.com/upload/4/46/W25Q128fv.pdf#page=58)

Runtime qualification is deferred.

## Nested NOR operations

See [suspended parents, bank isolation and nested writes](nesting.md).

## NOR protection

See [register-controlled protection](protection.md) for absolute and complemented regions, masked writes and freeze behavior.

## Stack-aware NOR resume

See [Resume selected levels of a NOR operation stack](resume_levels.md). Runtime qualification remains NOT_RUN.
