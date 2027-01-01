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

Runtime qualification is deferred.

## Nested NOR operations

See [suspended parents, bank isolation and nested writes](nesting.md).

## NOR protection

See [register-controlled protection](protection.md) for absolute and complemented regions, masked writes and freeze behavior.

## Stack-aware NOR resume

See [Resume selected levels of a NOR operation stack](resume_levels.md). Runtime qualification remains NOT_RUN.
