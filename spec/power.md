# NOR deep power-down

Enable flash_enabled and configure_power on the responder after declaring the other opcode maps and before serve(). Keep the power opcodes distinct from all other functions and aliases. Leave the policy unconfigured for the original behavior. The example numbers illustrate a device profile. Select timings and signature from the part data.

```systemverilog
  logic clk,rst_n,cs_n,sclk;
  logic [7:0] dq_in,dq_out,dq_oe;
  spi_responder_if flash(clk,rst_n,cs_n,sclk,dq_in,dq_out,dq_oe);
  initial begin
    flash.flash_enabled=1;
    flash.configure_power(8'hb9,8'hab,8'h17,3000,30000);
    flash.serve();
  end
  task automatic wake_flash(virtual spi_if bus);
    logic [7:0] signature;
    int status;
    bus.nor_power(0,2,8'hb9,8'hab,3,30000,signature,status);
  endtask
```

## Controller

Call nor_power on spi_if or use spi_nor_power_seq with command fields p_mode, p_action, p_enter_cmd, p_exit_cmd, p_dummy_bytes and p_settle_ns. Results are p_signature and p_status. Configure the same SPI mode at both ends, single-lane MSB-first SDR. Choose separate delays for entry and exit.

| Action | Frame | Result |
| --- | --- | --- |
| 0 | Enter opcode | Wait the configured controller settling time |
| 1 | Release opcode | Wait for recovery |
| 2 | Release opcode, dummy bytes, one read byte | Capture electronic signature, then wait |

Dummy count ranges from 0 to 255. Settling time is in whole nanoseconds. Status 1 reports invalid arguments and 4 reports an unknown signature. Status zero reports transport completion. There is no acknowledgement on the wire. Compare the received signature with the expected part and account for any bus pulls. The controller never queries target state.

## Responder

configure_power accepts the sleep opcode, release opcode, electronic signature, entry interval in ns, recovery interval in ns and optional dummy byte count (default three). Times start on chip-select release. Each frame uses the state at chip-select assertion, even if the deadline expires during that frame.

- POWER_READY accepts a single-byte sleep command only when no array operation is pending, suspended or busy. Entry clears write enable. Reading the signature while ready does not start recovery.
- POWER_ENTERING and POWER_WAKING suppress command effects and release the output pins.
- POWER_ASLEEP accepts release alone or release with dummy bytes followed by one or more signature bytes. Only the signature phase drives DQ1. Other commands leave the array and control state unchanged.
- Incomplete power frames with partial sampled bytes are ignored. Reset returns the power policy to POWER_READY. Sleep and wake retain committed array bytes.

Use power_state() locally on the responder for diagnostics. sleep_entries and wake_entries count accepted transitions. power_ignored counts rejected decoded frames with packet code bit 8 set. Explicit queued phase plans take precedence in the ready state, so leave the plan queue empty for automatic command decoding.

Runtime qualification remains NOT_RUN.
