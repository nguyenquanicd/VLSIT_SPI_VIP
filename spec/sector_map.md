# SPI NOR sector maps and erase planning

Use the existing SDR, single-lane, MSB-first NOR interface. The controller reads the SFDP signature, parameter headers, basic parameters and optional FF81h Sector Map Parameter Table over 5Ah. The controller and responder store separate instances of spi_service_types::nor_geometry. The sector masks refer to the original four basic-table erase slots in order. See the [SPI NOR SFDP field definitions](https://github.com/torvalds/linux/blob/master/drivers/mtd/spi-nor/sfdp.c) for the map and command descriptor layouts.

## Responder setup

Enable flash_enabled and populate sfdp using load_sfdp or the byte array. Call apply_sfdp before traffic and require a true return. A failed parse leaves the previous geometry in place. For a dynamic map supply sfdp_samples in detection descriptor order, one raw byte per descriptor. To expose a vendor configuration register to the controller, define a matching read operation with define_operation and preload its mapped storage byte. Keep register data and sfdp_samples consistent. Reapply the geometry when the configuration changes and no array operation is outstanding.

An absent sector table means one uniform region with every declared erase type. With a table, each region length is encoded in 256-byte units. The region sizes in each map must sum to the declared capacity. A zero type mask provides no sector erase. A command must be supported over the entire aligned erase unit. A disallowed mapped erase sets erase_error, clears write enable and leaves storage unchanged. The generic 20h fallback is disabled after applying SFDP. Existing protection, suspend and nesting policies still apply. Chip erase has its separate policy.

## Controller setup

Use spi_discover_sfdp_seq with p_samples supplied by the environment or spi_detect_sfdp_seq for on-wire configuration reads. Both return p_capacity and p_page_bytes in bytes, p_map_id, and parallel p_limits and p_type_masks queues. Each limit is exclusive and the first region starts at zero. An absent detection list selects map zero. A failed discovery or reset invalidates the controller geometry. Repeat discovery after switching devices or changing the active map.

For detection, list only part-specific read opcodes in p_permitted. Every command descriptor contributes one masked Boolean, most significant first. Up to eight descriptors are supported. The descriptor chooses no address, three bytes, four bytes or the current address length selected by p_four_byte. Supply p_variable_dummy in clocks for the variable encoding. The example assumes 05h and 35h are read-only commands on the attached device. Set opcode meanings and the status layout to match your device.

~~~systemverilog
  import spi_vip_pkg::*;
  task automatic prepare(spi_agent agent);
    spi_detect_sfdp_seq discover=new();
    spi_erase_range_seq erase=new();
    discover.command.p_permitted='{8'h05,8'h35};
    discover.start(agent.sequencer);
    if(discover.command.p_status) return;
    erase.command.p_start_addr=40'h0000010000;
    erase.command.p_length=96*1024;
    erase.command.p_max_commands=128;
    erase.command.p_polls=1000;
    erase.command.p_flag_op=8'h70;
    erase.command.p_execute_plan=0;
    erase.start(agent.sequencer);
    if(!erase.command.p_status)
      foreach(erase.command.p_opcodes[i])
        $display("opcode %h bytes %0d",erase.command.p_opcodes[i],erase.command.p_spans[i]);
  endtask
~~~

## Exact range erase

The example requests a plan only. spi_erase_range_seq uses p_start_addr and p_length in bytes. The planner chooses the largest aligned power-of-two unit permitted across every touched region without crossing a bank boundary or either requested endpoint. It rejects an unrepresentable interval or a plan exceeding p_max_commands before issuing traffic. p_opcodes and p_spans return the ordered commands and byte lengths. The first command starts at p_start_addr. Each subsequent command advances by the preceding span.

Set p_execute_plan to one for execution. Configure the actual three-byte or four-byte mode first. For banked addressing enable p_banked and set p_select_op, p_read_bank_op and p_bank_wren as in [banked transfers](banks.md). Otherwise select bank zero. Address-mode entry and exit are separate operations. Use only trusted parameter images with command definitions matching the device.

p_polls limits each busy wait. p_flag_op selects the profile flag-status read, with error bits 5 and 4. Zero disables that check. Clear existing sticky flags before starting. WEL must set before each erase and clear on completion. Status 0 means the requested operation completed, 1 indicates geometry, input or plan rejection, 3 a busy timeout, 4 an unexpected readback and 5 a flag error. p_completed counts the successfully acknowledged prefix in bytes. A later failure cannot undo earlier erases. An interrupted command may have modified storage even when excluded from that count.

The controller does not infer write protection or timing from the sector map. Configure these separately and size the UVM watchdog for all frames. Runtime qualification remains pending.

## NOR protection

See [register-controlled protection](protection.md) for absolute and complemented regions, masked writes and freeze behavior.

## Protection-aware erase planning

See [guarded_erase](guarded_erase.md) for strict rejection, optional skipping of locked sectors and register checks across bank boundaries.

## Per-device NOR geometry

See [Keep SPI NOR discovery and erase geometry separate per chip select](device_geometry.md). Runtime qualification remains NOT_RUN.

## Dedicated four-byte erase planning

See [SFDP 4BAIT](sfdp_4bait.md) to select four-byte erase opcodes using the same original erase slots and region masks.
