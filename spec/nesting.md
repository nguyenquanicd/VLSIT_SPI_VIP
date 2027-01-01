# Nested NOR program and erase

This optional stimulus policy extends [suspend and resume](suspend.md). Match the connected device's supported combinations. The depth register is a simulation profile extension with a user-selected opcode. It is disabled by default. Use ordinary frames for devices with a different status layout.

## Example

Call configure before starting the responder. In three-byte mode on bank zero, launch a 4 KiB erase at 001000h and suspend it using nor_control action 1. Then call write_other_page. The page starts immediately beyond the erase region. After a successful child command the erase remains suspended. Use action 3 to resume the outermost operation and wait for it.

~~~systemverilog
  import spi_vip_pkg::*;
  task automatic configure(virtual spi_responder_if peer);
    peer.flash_enabled=1; peer.suspend_enabled=1;
    peer.operation_limit=3; peer.nested_erase=1;
    peer.depth_opcode=8'h7c;
    peer.page_size=256; peer.sector_size=4096;
  endtask
  task automatic write_other_page(spi_agent agent);
    spi_nor_nested_seq s=new();
    s.command.p_address=24'h002000;
    s.command.p_unit_bytes=256;
    s.command.p_payload='{8'h42,8'h24};
    s.command.p_depth_op=8'h7c; s.command.p_flag_op=8'h70;
    s.command.p_polls=4096;
    s.start(agent.sequencer);
    $display("result %0d parent depth %0d flags %h",s.command.status,
             s.command.p_parent_depth,s.command.p_flags);
  endtask
~~~

## Policy

* operation_limit counts all pending operations including the foreground. The default of one retains the single-operation policy. Set it between 2 and 255 to allow nested programming. Enable nested_erase separately for sector or registered block erases. Chip erase cannot nest.
* At each level, suspend the current operation before launching another. One operation runs at a time. Each parked record retains its absolute address, remaining duration, operation type and staged bytes. Completing the foreground restores its immediate parent in the suspended state. Reset discards all unfinished records. Already committed data remains.
* The responder checks the entire page or erase block against every pending range and protected sector. For bank isolation set distinct_banks_only. This compares the high address bits beyond the configured three or four address bytes. Keep the address width constant and use the bank register to switch banks. Reads of suspended regions return FFh.
* A protected, overlapping or over-limit launch sets the corresponding sticky error and preserves the previous operation. Clear stale errors before continuing. Flag bits 6 and 2 describe only the foreground. When multiple levels are parked, use the stack-aware resume service to finish selected levels and report the restored depth. Action 3 expects no suspended foreground when it returns.

## Service contract

Configure depth_opcode to an unused, nonzero command. The first returned byte is the total pending depth. The second is a modulo-256 count of accepted array operations since reset. Use the same value for depth_op. Serialize access to the node during the command.

nor_nested and spi_nor_nested_seq require a suspended foreground. They issue a page program or aligned erase on the current bank with the same geometry arguments as nor_launch. They poll busy, read flags, then require restoration of the original depth and suspension type and exactly one counter increment modulo 256. This also detects ignored opcodes when the operation would otherwise finish before the first poll.

Status 6 indicates missing suspension, unexpected depth, unexpected launch count or incorrect parent restoration. Other codes follow the suspend API. A timeout may leave a running child. Inspect the status before retrying or resuming. The service performs no data readback. Runtime qualification remains pending.

## Stack-aware NOR resume

See [Resume selected levels of a NOR operation stack](resume_levels.md). Runtime qualification remains NOT_RUN.
