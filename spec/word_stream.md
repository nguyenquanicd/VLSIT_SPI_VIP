# Mixed-width SPI words

Use word_stream or spi_word_stream_seq to hold CS low across a nonempty sequence of words. Set mode once per selection. Provide one entry per word in lanes, widths, directions, ddrs, lsbs and gaps. Width is in bits, up to 2147483647, divisible by the selected lane count (1, 2, 4 or 8).

| Direction | Drive | Capture |
| --- | --- | --- |
| 0 | Low lanes | None |
| 1 | Released | DQ1 for serial, low lanes otherwise |
| 2 | DQ0 | DQ1, serial duplex only |
| 3 | Released | DQ0, serial shared wire only |

Concatenate TX words for directions 0 and 2 only. Each starts on a new 32-bit chunk, low chunk first. lsbs selects low groups first. Within a group the lowest bit uses the lowest lane. Read rx from offsets[i] inclusive through offsets[i+1] exclusive using the same packing. flags[i] bits 0 and 1 record X and Z. Status 1 rejects malformed plans before CS. Status 3 retains captured data on unknown or floating inputs.

gaps counts released half-cycle edges before each word. SDR uses two edges per group with mode bit zero selecting the sampling phase. DDR samples every edge. Odd edge totals shift the following edge polarity. Choose gaps to match the target. For shared-wire reads resolve DQ0 externally. The existing [byte plan](serial_timing.md) responder and monitor require byte-oriented geometry. Use a compatible external endpoint for arbitrary widths.

The example exchanges nine bits, sends seventeen LSB-first bits and reads 36 quad DDR bits. RX offsets are 0, 1, 1, 3.

```systemverilog
  import spi_vip_pkg::*;
  task automatic example(spi_agent agent);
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
    s.start(agent.sequencer);
  endtask
```

Runtime qualification remains NOT_RUN.
