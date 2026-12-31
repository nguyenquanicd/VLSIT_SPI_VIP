# Mixed-width SPI words

Use word_stream or spi_word_stream_seq to hold CS low across a nonempty sequence of words. Set mode once per selection. Provide one entry per word in lanes, widths, directions, ddrs, lsbs and gaps. Width is in bits, up to 2147483647, divisible by the selected lane count (1, 2, 4 or 8).

| Direction | Drive | Capture |
| --- | --- | --- |
| 0 | Low lanes | None |
| 1 | Released | DQ1 for serial, low lanes otherwise |
| 2 | DQ0 | DQ1, serial duplex only |
| 3 | Released | DQ0, serial shared wire only |

Concatenate TX words for directions 0 and 2 only. Each starts on a new 32-bit chunk, low chunk first. lsbs selects low groups first. Within a group the lowest bit uses the lowest lane. Read rx from offsets[i] inclusive through offsets[i+1] exclusive using the same packing. flags[i] bits 0 and 1 record X and Z. Status 1 rejects malformed plans before CS. Status 3 retains captured data on unknown or floating inputs.

gaps counts released half-cycle edges before each word. SDR uses two edges per group with mode bit zero selecting the sampling phase. DDR samples every edge. Odd edge totals shift the following edge polarity. Choose gaps to match the target. For shared-wire reads resolve DQ0 externally. Use set_words and post_words for arbitrary lengths. Keep [post_phases](serial_timing.md) for byte-oriented traffic.

## Responder and passive monitor

Describe each word with spi_service_types::word_t. Copy lanes, width in bits, direction, gap in edges, ddr and lsb from the source schedule. Add exactly ceil(width / 32) low-first reply chunks for each direction other than 0. Preload one plan per CS. Byte and word plans share one FIFO, including reset flushing. Use the posting tasks because the internal plans mailbox now stores both formats.

Set the responder clock mode and configure the monitor while idle. set_words snapshots geometry and discards reply values. The monitor reads pins independently. Calling set_plan replaces the word schedule, including when passed an empty queue to restore automatic decoding. Use a common reference clock and resolve shared pins externally.

* The responder emits complete words as low-first 32-bit chunks. side identifies the word index, count counts chunks and mask marks valid target-driven bits. data records received bits for directions 0 and 2 and sent bits otherwise. returned records the target contribution, zero during writes. Code 1 marks early deselection and 2 extra edges.
* The monitor groups words, returned and enables into low-first bytes, starting each word on a new byte. Unused upper bits are zero. Use enables and direction to select meaningful pin values. valid_bits excludes padding. Unexpected drive enables on sample edges, driven dummy edges, truncated words and extra edges mark the transfer malformed.

The example exchanges nine bits, sends seventeen LSB-first bits and reads 36 quad DDR bits. RX offsets are 0, 1, 1, 3. The monitor stores 2, 3 and 5 bytes respectively.

~~~systemverilog
  import spi_vip_pkg::*;
  task automatic example(spi_agent agent,spi_cfg cfg,spi_responder peer);
    spi_service_types::word_t plan[$],w;
    spi_word_stream_seq s;
    s=new();
    s.command.p_mode=3;
    s.command.p_lanes='{1,1,4};
    s.command.p_widths='{9,17,36};
    s.command.p_directions='{2,0,1};
    s.command.p_ddrs='{0,0,1};
    s.command.p_lsbs='{0,1,0};
    s.command.p_gaps='{0,0,2};
    s.command.p_tx='{32'h155,32'h12345};
    foreach(s.command.p_widths[i]) begin
      w.width=s.command.p_widths[i]; w.lanes=s.command.p_lanes[i];
      w.direction=s.command.p_directions[i]; w.gap=s.command.p_gaps[i];
      w.lsb=s.command.p_lsbs[i]; w.ddr=s.command.p_ddrs[i];
      w.reply.delete();
      if(i==0) w.reply='{32'h105};
      if(i==2) w.reply='{32'h89abcdef,32'h7};
      plan.push_back(w);
    end
    cfg.set_words(s.command.p_mode,plan);
    peer.vif.mode=s.command.p_mode;
    peer.post_words(plan);
    s.start(agent.sequencer);
  endtask
~~~

Runtime qualification remains NOT_RUN.

## Selection trains

See [Queue SPI clock modes and mixed word and byte selections](selection_train.md). Runtime qualification remains NOT_RUN.

## Per-selection timing

See [Schedule setup and hold timing per SPI chip selection](cs_timing.md). Runtime qualification remains NOT_RUN.

## Mixed byte and word phases

See [Combine SPI byte phases and arbitrary words under a single selection](mixed_words.md). Runtime qualification remains NOT_RUN.

## Trailing word-stream dummy edges

See [Emit released trailing SPI clock edges before chip deselection](trailing_dummy.md). Runtime qualification remains NOT_RUN.
