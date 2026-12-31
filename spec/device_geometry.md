# SPI NOR geometry per chip select

Use the [chip-select router](multi_select.md) with matching device_count. Set target_device on a SPI UVM item to select one device for the entire command. It applies to the plain item and all service commands. The default -1 inherits the interface selection. The driver restores the prior selection after completion or abort. A selection outside the device range returns status 1 before asserting CS. selection_train can still specify a device per entry.

For direct interface calls use select_device(index) while CS is idle and check its return value. Keep the selection stable through all frames belonging to discovery, bank transfers or erase. Configure device-specific modes, address widths, bank opcodes and status rules on each command as required by the attached parts.

SFDP discovery and automatic sector detection replace geometry only for the selected device. Failure invalidates that device's geometry. Reset clears every geometry entry. Inspect get_device_geometry(index) to read a device's geometry handle. The legacy geometry field remains the device-zero handle.

Both plan_erase and guarded_erase resolve sector sizes, capacity and region maps from the current device. Each chip must have its own successful discovery before these commands can use it. Re-discover after changing the flash configuration if that changes the reported map.

The example discovers two devices with different clock modes. Connect each responder to its own routed CS and configure its mode and SFDP image before starting.

~~~systemverilog
  import spi_vip_pkg::*;
  task automatic example(spi_agent agent);
    spi_discover_sfdp_seq flash0=new();
    spi_discover_sfdp_seq flash1=new();
    flash0.command.target_device=0; flash0.command.p_mode=0;
    flash1.command.target_device=1; flash1.command.p_mode=3;
    flash0.start(agent.sequencer);
    if(flash0.command.status) return;
    flash1.start(agent.sequencer);
    if(flash1.command.status) return;
  endtask
~~~


Runtime qualification remains NOT_RUN.
