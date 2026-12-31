# Protection-aware SPI NOR erase planning

Use guarded_erase or spi_guarded_erase_seq after [SFDP discovery](sector_map.md). The controller owns an independent copy of the part policy. It never reads responder internals. Provide the correct geometry, address mode, bank commands and [protection encoding](protection.md) for the attached device. Reserve the link and keep configuration, static locks and geometry stable for the operation.

## Policy

* Supply parallel lock_first and lock_limit queues of absolute byte intervals, each including its start and excluding its limit. They can overlap or arrive out of order. Expand hardware sector locks to whole protected sectors. Empty queues mean no static locks.
* For a dedicated single-byte protection read, supply guard_op, nonzero guard_mask and the expected masked guard_code in position. Supply the matching first and limit interval. With complement set this interval is the only area the register allows. Static locks always apply. For static locks alone leave guard_mask, guard_code, first, limit and complement at zero.
* Choose distinct opcodes for bank access, flag reads, the guard and erase commands. Use only read opcodes known to be side-effect free for the attached part. A live guard must describe a global register independent of bank selection. Use a nonzero poll budget for live reads or execution.
* By default an intersection with a supplied lock stops the entire request. Set skip_locked to plan only unlocked portions. The planner counts overlapping locks once, requires exact coverage of every remaining portion and never expands an erase across a locked boundary. max_commands applies across all portions combined. A fully skipped request succeeds with no commands and skipped equal to length.

## Execution and diagnostics

The controller constructs all command addresses, opcodes and spans before issuing WREN. A static preview performs no bus transfers. A live preview waits for idle and reads the guard before publishing the plan. Set execute_plan to issue commands. The controller recomputes the plan on each call and checks the masked register before every erase. It never changes the protection register. An external change between guard and command remains possible.

Status 1 indicates invalid arguments or an unrepresentable plan. Status 6 indicates a locked intersection in strict mode. Status 7 indicates unknown or mismatched guard readback. Other failures propagate from polling, bank access or erase execution. Inspect observed for the most recent guard read. It is unknown when no read occurred. The initial guard must pass before output queues are published.

Once execution starts, completed counts bytes in the successful command prefix, excluding skipped bytes. Use addresses and spans to locate the next command. An error can leave earlier sectors erased or a command in progress. Check device status before retrying. Set the UVM watchdog to cover the complete plan including guard polls.

## Preview example

This example assumes a 32 MiB part with 4 KiB erase support on both sides of a 16 MiB bank boundary, the illustrative top protection encoding and one additional static lock. Replace all example opcodes and ranges with the device settings. The request covers 128 KiB and skips 4 KiB.

~~~systemverilog
  import spi_vip_pkg::*;
  task automatic preview(spi_agent agent);
    spi_guarded_erase_seq plan=new();
    plan.command.p_banked=1;
    plan.command.p_select_op=8'h17;
    plan.command.p_read_bank_op=8'h16;
    plan.command.p_bank_wren=1;
    plan.command.p_start_addr=40'h00fff000;
    plan.command.p_length=64'h20000;
    plan.command.p_max_commands=32;
    plan.command.p_polls=256;
    plan.command.p_flag_op=8'h70;
    plan.command.p_lock_first='{64'h1001000};
    plan.command.p_lock_limit='{64'h1002000};
    plan.command.p_guard_op=8'h35;
    plan.command.p_guard_mask=8'h0c;
    plan.command.p_guard_code=4;
    plan.command.p_first=64'h1ff0000;
    plan.command.p_limit=64'h2000000;
    plan.command.p_skip_locked=1;
    plan.command.p_execute_plan=0;
    plan.start(agent.sequencer);
    if(plan.command.completion!=spi_item::OK || plan.command.p_status) return;
    foreach(plan.command.p_addresses[i])
      $display("erase %h at %h bytes %0d",plan.command.p_opcodes[i],
               plan.command.p_addresses[i],plan.command.p_spans[i]);
  endtask
~~~

Runtime qualification remains deferred.

## Per-device NOR geometry

See [Keep SPI NOR discovery and erase geometry separate per chip select](device_geometry.md). Runtime qualification remains NOT_RUN.
