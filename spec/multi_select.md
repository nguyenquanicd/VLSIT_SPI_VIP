# Multiple chip selects in a SPI train

Set spi_if.device_count to the number of routed targets and instantiate spi_cs_router with the same count. Connect its active-low vector to the individual target chip selects. Connect the clock and resolved data lanes to all targets, observing each endpoint's output enables. The router uses logical cs_n and selected_device to assert at most one output. During reset and when the selector matches no target, all chip selects are inactive.

Pass a zero-based devices entry per transfer_t to selection_train, or set p_devices on the existing UVM command. The list is validated before the first selection. The controller changes selected_device while CS is inactive and restores the previous selection when the train finishes. The UVM driver also restores it after reset or watchdog interruption. With an empty list, every transfer uses the current selection. Allow sufficient idle_ticks for device-specific deselection and clock polarity changes.

The controller-side monitor reports selected_device on raw samples and decoded transfers. It flags a selector change observed while CS is low. The monitor layout FIFO remains in bus order. Each target responder uses its own reply queue and sees only its routed selections. This setup observes controller selection intent. To check the physical CS wiring, observe the routed pins separately.

The example routes two scripted selections to separate devices. Configure layouts and target replies for the indicated modes before starting the command.

~~~systemverilog
  import spi_vip_pkg::*;
  logic clk,rst_n;
  wire [1:0] device_cs_n;
  spi_if bus(clk,rst_n);
  spi_cs_router #(2) route(rst_n,bus.cs_n,bus.selected_device,device_cs_n);
  task automatic example(spi_agent agent);
    spi_selection_train_seq seq=new();
    spi_service_types::transfer_t a,b;
    spi_service_types::phase_t phase_data;
    bus.device_count=2;
    phase_data.lanes=1; phase_data.bytes='{8'h9f};
    a.clock_mode=0; a.phases.push_back(phase_data);
    phase_data.read_en=1; phase_data.bytes='{0,0};
    b.clock_mode=3; b.idle_ticks=4; b.phases.push_back(phase_data);
    seq.command.p_train='{a,b};
    seq.command.p_devices='{0,1};
    seq.start(agent.sequencer);
  endtask
~~~


Runtime qualification remains NOT_RUN.

## Per-device NOR geometry

See [Keep SPI NOR discovery and erase geometry separate per chip select](device_geometry.md). Runtime qualification remains NOT_RUN.

## Per-selection timing

See [Schedule setup and hold timing per SPI chip selection](cs_timing.md). Runtime qualification remains NOT_RUN.
