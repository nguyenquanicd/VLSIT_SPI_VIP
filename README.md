# SPI / QSPI / OSPI · spi_vip

**Development preview · NOT_RUN · no approved gates**

Mode 0, MSB first, 8-bit full-duplex SPI or half-duplex quad/octal data. Deferred scope includes Modes 1–3, flash command policy and DDR.

[Draft contract](spec/spi_vip_spec.md) · [Interface and transfer task](hdl/spi_if.sv) · [Active example](examples/quickstart/spi_quickstart.sv) · [Passive example](examples/passive/spi_passive.sv)

Compile UVM first and expose its macro headers. From this root use sim/quickstart.f or sim/passive.f. From an external directory use `python /path/to/sim/run.py quickstart vlog -sv +incdir+/path/to/uvm/src` with UVM mapped. Instantiate spi_if(clk,rst_n) in your top, connect the peer pins, create the example environment in your test and set its virtual interface using the vif key. The active example issues one default request. The passive environment relies on the enclosing test for phase duration.

The sample stream is agent.monitor.samples. The item test checks constructor defaults only. No simulation, interoperability, coverage closure or release claim.

[Checker](hdl/spi_checker.sv) · [Preview configuration](spec/vip_config.json) · [Parent catalog](https://github.com/nguyenquanicd/VLSIT_OPEN_VIP_CORE)

The preview configuration documents the source interface. It has not been approved as a flow input. The self-test covers item construction only. The shared base snapshot comes from VLSIT_ASIC_VIP_DESIGN_AI_FLOW d27f1da35e6d.
