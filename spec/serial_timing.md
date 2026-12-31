# SPI mixed-rate phase plans

The source, responder and monitor can share an ordered list of spi_service_types::phase_t. Set a common clock mode for the entire chip selection. Specify lanes, ddr, lsb, read_en and dummy_edges separately per phase. Direction is from the initiator perspective. The byte queue provides write data or the responder payload. The source replaces read placeholders in place.

Preload exactly one plan per planned CS assertion with peer.post_phases. A queued plan overrides the generic and flash paths for that selection only. With no plan the existing paths remain active. Set flush_on_reset before service to drop pending plans on reset. Use cfg.set_plan while idle to copy the phase geometry into the monitor. Configure a new geometry before the next transaction if it differs.

Drive the source and peer with the same reference clock. A data symbol remains stable until the reference rising edge after its SCLK sampling edge. Dummy counts are edges, including odd counts. SDR consumes two edges per group and DDR one. The scripted target returns serial data on lane 1. For multiple lanes it drives the low lanes during reads and releases them during writes. Use a separate connection for each direction or resolve the bidirectional pins externally.

The responder observation has one data element per complete byte. side holds the zero-based phase index, mask is FF for target-driven bytes and zero for writes. Code 1 indicates early deassertion and code 2 indicates extra clock activity. An application must still select commands, dummy counts and bus-turnaround intervals appropriate to its device.

## UVM example

~~~systemverilog
task automatic read_mixed(input spi_vip_pkg::spi_agent source,
                          input spi_vip_pkg::spi_responder peer,
                          input spi_vip_pkg::spi_cfg cfg);
  spi_vip_pkg::spi_transaction_seq seq=new();
  spi_service_types::phase_t entry;
  entry.lanes=1; entry.ddr=0; entry.read_en=0; entry.lsb=0;
  entry.dummy_edges=0; entry.bytes='{8'h31};
  seq.command.p_phases.push_back(entry);
  entry.lanes=4; entry.bytes='{8'h10,8'h20};
  seq.command.p_phases.push_back(entry);
  entry.lanes=8; entry.ddr=1; entry.read_en=1;
  entry.dummy_edges=3; entry.bytes='{8'ha5,8'h5a};
  seq.command.p_phases.push_back(entry);
  seq.command.p_mode=0;
  cfg.set_plan(seq.command.p_mode,seq.command.p_phases);
  peer.vif.mode=seq.command.p_mode;
  peer.post_phases(seq.command.p_phases);
  seq.command.p_phases[2].bytes='{0,0};
  seq.start(source.sequencer);
endtask
~~~

Static compilation only. Runtime qualification is deferred.

## Variable-length SPI words

See [word_stream](word_stream.md) for mixed widths, rates and directions within one CS interval. Qualification remains NOT_RUN.

## SPI word plans

Use [post_words and set_words](word_stream.md#responder-and-passive-monitor) for non-byte-aligned words, serial duplex and shared DQ0 reads. Byte and word plans share a FIFO. Use the posting tasks to access the updated mailbox. Runtime qualification remains NOT_RUN.

## Selection trains

See [Queue SPI clock modes and mixed word and byte selections](selection_train.md). Runtime qualification remains NOT_RUN.

## Per-selection timing

See [Schedule setup and hold timing per SPI chip selection](cs_timing.md). Runtime qualification remains NOT_RUN.

## Mixed byte and word phases

See [Combine SPI byte phases and arbitrary words under a single selection](mixed_words.md). Runtime qualification remains NOT_RUN.
