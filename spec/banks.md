# Banked NOR transfers

Enable bank_enabled on the flash responder. Configure distinct bank_write_opcode and bank_read_opcode values that do not conflict with aliases, commands or status registers. Set bank_needs_wren if the register write consumes a write enable. The bank is volatile and resets to zero. The example uses a configurable stimulus profile. Choose opcodes and timing from the actual part.

The bank byte extends a three-byte address to 32 bits or a four-byte address to 40 bits. Match four_byte at both ends before the transfer. The SFDP geometry parser accepts densities through 2^43 bits. A density alone does not configure a bank register. Sparse storage, protect and erase use absolute addresses. Registered three- and four-byte operations add the bank offset to their configured base. Five-byte custom commands use the address directly. SFDP reads remain unbanked. Chip erase still spans the array.

Call bank_transfer directly or start spi_bank_transfer_seq with the corresponding p_ fields. The caller owns chip select throughout the sequence of frames. Use SDR, MSB first and matching modes.

| action | Input | Behavior |
|---|---|---|
| 0 | Queue of read placeholders | Split at bank boundaries, use 03h or 6Bh with eight dummy clocks |
| 1 | Bytes to program | Split at page and bank boundaries, use 02h or 32h |
| 2 | Empty queue | Erase one aligned block with erase_op and erase_size |

Each chunk selects and reads back the bank. Programs and erases issue WREN and check WEL. Use a positive poll bound for each wait and allow enough total time in the UVM watchdog. The last selected bank stays active. Supply flag_op to read sticky erase and program errors in bits 5 and 4. Clear previous errors before the operation. Zero disables the flag check. With checking disabled, a completed command may have been ignored by a protected device.

Status 1 indicates invalid geometry or input, 3 a busy timeout, 4 an unknown busy state or failed register check, and 5 a sticky error. completed counts bytes in finished chunks before the first error. A failed write may already have affected the array. Do not retry blindly.

## Example across 4 GiB

Connect the interfaces through resolved pins and start the responder with clock mode zero. The following task programs two 32-byte chunks in adjacent banks.

~~~systemverilog
task automatic bank_example(virtual spi_if bus,virtual spi_responder_if peer);
  logic [7:0] bytes[$];
  int unsigned completed;
  int status;
  peer.flash_enabled=1;
  peer.four_byte=1;
  peer.bank_enabled=1;
  peer.bank_needs_wren=1;
  peer.bank_write_opcode=8'hc5;
  peer.bank_read_opcode=8'hc8;
  peer.capacity_bytes=64'h200000000;
  repeat(64) bytes.push_back(8'ha5);
  bus.bank_transfer(0,1,8'hc5,8'hc8,1,40'h00ffffffe0,1,1,
                    256,4096,50000,8'h20,8'h70,bytes,completed,status);
  $display("status %0d completed %0d",status,completed);
endtask
~~~

## Passive observation

Set monitor_nor, monitor_four_byte, monitor_bank_read, monitor_bank_select, monitor_erase and monitor_mode on spi_cfg to match the profile. Leave phases empty. The decoder infers single and quad widths from the opcode and skips fast-read dummy clocks. A bank write invalidates the cached bank. The next bank read supplies the high byte. Consume nor_address only when nor_address_valid is set. Explicit phase plans take precedence for custom commands.

Runtime qualification remains pending.

## Interruptible NOR operations

See [program and erase suspend, reads and resume](suspend.md).

## Nested NOR operations

See [suspended parents, bank isolation and nested writes](nesting.md).

## Sector maps

See [SFDP discovery and erase planning](sector_map.md) for mixed-region flash, configuration reads and exact erase ranges.

## NOR protection

See [register-controlled protection](protection.md) for absolute and complemented regions, masked writes and freeze behavior.

## Protection-aware erase planning

See [guarded_erase](guarded_erase.md) for strict rejection, optional skipping of locked sectors and register checks across bank boundaries.

## Dedicated four-byte instructions

See [dedicated four-byte instructions](dedicated_4byte.md) for commands carrying a full 32-bit array address.
