# Per-selection timing

Use `p_setup_extra` and `p_hold_extra` with `spi_selection_train_seq`. Each queue can be empty or provide one unsigned tick count per transfer. An empty queue uses zero additional ticks for that interval. The controller validates both queues before selecting any device. Set them alongside `p_devices` when routed targets need different timing.

Setup ticks run after CS goes low and before any dummy edge or data phase. Hold ticks extend the low CS interval after the last transfer edge and before the existing deassertion sequence. The clock does not toggle during these added waits. The existing `idle_ticks` setting extends the inactive interval before a selection and remains separate. All four clock modes, byte phases and variable-word transfers use the same timing controls.

Direct `transaction` and `word_stream` calls accept optional scalar setup and hold counts after status. Direct `selection_train` accepts the timing queues after the device queue. The default values preserve the previous timings. Allow for the additional ticks in the UVM watchdog and in any target or monitor timeout that measures the selected interval.

The example assumes two routed targets and preconfigured target and monitor layouts.


~~~systemverilog

  import spi_vip_pkg::*;
  task automatic timed_select(spi_agent agent);
    spi_selection_train_seq seq=new();
    spi_service_types::transfer_t first,second;
    spi_service_types::phase_t command;
    spi_service_types::word_t reply;
    command.lanes=1; command.bytes='{8'h9f};
    first.clock_mode=0; first.phases='{command};
    reply.lanes=4; reply.width=16; reply.direction=1; reply.ddr=1;
    second.clock_mode=3; second.idle_ticks=6; second.words='{reply};
    seq.command.p_train='{first,second};
    seq.command.p_devices='{0,1};
    seq.command.p_setup_extra='{3,5};
    seq.command.p_hold_extra='{2,4};
    seq.start(agent.sequencer);
  endtask

~~~


Runtime qualification remains NOT_RUN.

## Trailing word-stream dummy edges

See [Emit released trailing SPI clock edges before chip deselection](trailing_dummy.md). Runtime qualification remains NOT_RUN.
