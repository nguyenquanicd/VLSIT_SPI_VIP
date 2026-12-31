# SPI mode changes across chip selections

Use selection_train or spi_selection_train_seq to issue an ordered queue of spi_service_types::transfer_t under one driver grant. Each entry asserts the same CS once. clock_mode specifies CPOL and CPHA. idle_ticks adds reference ticks with CS high and SCLK at the next idle polarity before the standard setup interval. The entire request is checked for valid lengths and lane geometry before the first selection.

* Populate exactly one of phases or words per entry. For [byte phases](serial_timing.md) leave tx empty and use phase bytes as write data or read placeholders. Reads replace the corresponding bytes. For [variable words](word_stream.md) put source data in tx and consume rx, offsets and flags from that entry.
* On the target, post_phases and post_words accept an optional second argument selecting mode 0 through 3. Omission uses the interface mode at selection time. Each scripted reply snapshots its mode at CS assertion and records it in packet.meta. Keep a powered flash target ready when using scripted traffic.
* On the live monitor configuration queue_phases and queue_words take mode first and snapshot geometry only. Enqueue one valid layout per CS. The decoder records clock_mode and queued_layout, checks initial clock polarity for queued layouts and waits for deselection after a decoder timeout. When the FIFO empties, the persistent plan or automatic decoder resumes.
* Use flush_layouts_on_reset together with responder flush_on_reset to discard queued selections after reset. A consumed plan is never replayed. Reconcile unissued selections after an outer driver timeout.
* completed counts finished selections and codes contains their individual results. The first nonzero result becomes status. Word sample faults retain the data and allow later selections to proceed. Invalid plans return status 1 before driving. Set the watchdog for all selections and idle intervals.

The example sends two mode 0 bytes then a mode 3 full-duplex 13-bit word. The target payload is supplied separately from the source and monitor schedules.

~~~systemverilog
  import spi_vip_pkg::*;
  task automatic example(spi_agent src,spi_cfg cfg,spi_responder peer);
    spi_selection_train_seq s=new();
    spi_service_types::transfer_t a,b;
    spi_service_types::phase_t phase_a;
    spi_service_types::word_t word_b;
    phase_a.lanes=1; phase_a.read_en=0; phase_a.ddr=0;
    phase_a.lsb=0; phase_a.dummy_edges=0; phase_a.bytes='{8'h31,8'h42};
    a.clock_mode=0; a.phases.push_back(phase_a);
    word_b.width=13; word_b.direction=2; word_b.lanes=1;
    word_b.gap=0; word_b.ddr=0; word_b.lsb=1;
    b.clock_mode=3; b.idle_ticks=4; b.words.push_back(word_b);
    b.tx='{32'h1abc};
    s.command.p_train='{a,b};
    if(!cfg.queue_phases(0,a.phases) || !cfg.queue_words(3,b.words)) return;
    peer.post_phases(a.phases,0);
    b.words[0].reply='{32'h157};
    peer.post_words(b.words,3);
    s.start(src.sequencer);
  endtask
~~~


Runtime qualification remains NOT_RUN.

## Multiple chip selects

See [Route mixed SPI selections to individual devices and tag captured frames](multi_select.md). Runtime qualification remains NOT_RUN.

## Per-selection timing

See [Schedule setup and hold timing per SPI chip selection](cs_timing.md). Runtime qualification remains NOT_RUN.

## Mixed byte and word phases

See [Combine SPI byte phases and arbitrary words under a single selection](mixed_words.md). Runtime qualification remains NOT_RUN.
