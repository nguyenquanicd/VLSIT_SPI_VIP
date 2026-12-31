# Register-controlled NOR protection

This optional stimulus policy uses a dedicated one-byte register. Select the opcodes, field encoding, capacity and reset state from the device documentation. The example is an illustrative 32 MiB profile. It does not assign a universal meaning to 35h or 31h. Use single-lane SDR, MSB first. Configure the peer before serve, after installing its geometry, erase commands, banks, aliases and other opcode policies.

~~~systemverilog
  import spi_vip_pkg::*;
  function automatic void configure_peer(virtual spi_responder_if peer);
    peer.flash_enabled=1; peer.capacity_bytes=64'h2000000;
    if(!peer.define_protection(0,0,0) ||
       !peer.define_protection(4,64'h1ff0000,64'h2000000) ||
       !peer.define_protection(8,0,64'h10000) ||
       !peer.define_protection(12,0,64'h10000,1) ||
       !peer.configure_protection(8'h35,8'h31,8'h0c,0,8'h80))
      $fatal(1,"Protection profile");
  endfunction
  task automatic protect_top(spi_agent agent);
    spi_nor_protection_seq s=new();
    s.command.p_mode=0; s.command.p_read_op=8'h35; s.command.p_write_op=8'h31;
    s.command.p_mask=8'h0c; s.command.p_value=4; s.command.p_polls=128;
    s.start(agent.sequencer);
    $display("status %0d register %h",s.command.status,s.command.p_observed);
  endtask
~~~

## Region encoding

define_protection(code, first, limit, complement) maps a masked register value to an absolute byte interval including first and excluding limit. Pass the encoded bits in position. With complement set, the interval is the only unprotected region. The empty interval with complement clear protects nothing. The same empty interval with complement set protects the entire array.

| Field | Example region |
| --- | --- |
| 00h | None |
| 04h | Top 64 KiB |
| 08h | Bottom 64 KiB |
| 0Ch | Everything except the bottom 64 KiB |

configure_protection takes read and write opcodes, field mask, reset byte and optional freeze mask. Reserve distinct opcodes and keep the map stable while running. The reset field must be defined. A set freeze bit prevents later register writes until reset. Set protection_inhibit to model a board-level prohibition. This is a logical input controlled by the testbench. No physical WP pin is inferred.

The responder checks the register in addition to protect() sectors. A program is rejected if its page intersects a protected range. Erases check the full erase span. Chip erase requires the entire device to be unlocked. Absolute addresses retain their protection across bank changes. A register write is ignored during active busy time. A suspended operation, missing WREN, inhibited or frozen register, invalid encoding or malformed register payload rejects the write and clears WEL. The rejected_protection_writes counter and flag status bit 3 record rejections. The configured clear-flags opcode clears the sticky indication. Reset restores the configured register byte and clears the counter. Static sector locks remain separate.

## Controller

nor_protection waits for idle, reads the register and updates only the requested bits. A zero mask reads only. An unchanged byte skips WREN and writing. For changes it sends WREN, writes the merged byte, polls again and compares the entire readback. Inspect prior_value, observed and status. A poll timeout gives 3 and an unknown or mismatched readback gives 4. Set the UVM watchdog for all frames. Readback cannot establish device-specific behavior on an absent or unresponsive part.

Static compilation only. Functional qualification is pending.

## Protection-aware erase planning

See [guarded_erase](guarded_erase.md) for strict rejection, optional skipping of locked sectors and register checks across bank boundaries.
