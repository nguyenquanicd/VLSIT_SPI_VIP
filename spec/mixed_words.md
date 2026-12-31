# Mixed byte and word phases

Use `spi_service_types::append_phase_words` to append byte phases to a word layout and its transmit queue. It converts each byte to an eight-bit word with the original lane count, SDR or DDR mode, and bit order. Write bytes become transmit chunks. Read bytes become target reply chunks for the shared plan. An empty byte phase can contribute dummy edges before the next nonempty phase. To place a dummy interval before an explicitly inserted word, use that word's `gap`.

Append custom-width words between converted byte phases and send the composite layout through one `word_stream` operation. `spi_word_stream_seq.command.set_words` copies geometry and transmit data into the existing command fields after validating both. For a routed selection train, place the completed queues directly into a transfer's `words` and `tx` fields.

Provide the same geometry to the passive monitor and responder. The controller holds CS for the entire composite layout. Controller captures are packed in the ordinary word offsets, including one output chunk for each converted read byte. A failed append leaves the queues intact. The composer also represents trailing dummy edges as a zero-width terminal entry.

The example sends a one-lane command, a 20-bit quad DDR address and two quad DDR data bytes in one selection.


~~~systemverilog

  import spi_vip_pkg::*;
  import spi_service_types::*;
  task automatic mixed(spi_agent agent,spi_responder peer,spi_cfg cfg);
    spi_word_stream_seq seq=new();
    phase_t command,data_phase;
    word_t plan[$],address_word;
    logic [31:0] tx[$];
    command.lanes=1; command.bytes='{8'heb};
    if(!append_phase_words('{command},plan,tx)) return;
    address_word.lanes=4; address_word.width=20; address_word.direction=0;
    address_word.ddr=1;
    plan.push_back(address_word);
    tx.push_back(32'h13579);
    data_phase.lanes=4; data_phase.ddr=1; data_phase.read_en=1;
    data_phase.dummy_edges=4; data_phase.bytes='{8'h12,8'h34};
    if(!append_phase_words('{data_phase},plan,tx)) return;
    seq.command.p_mode=0;
    if(!seq.command.set_words(plan,tx)) return;
    peer.post_words(plan,0);
    if(!cfg.queue_words(0,plan)) return;
    seq.start(agent.sequencer);
  endtask

~~~


Runtime qualification remains NOT_RUN.

## Trailing word-stream dummy edges

See [Emit released trailing SPI clock edges before chip deselection](trailing_dummy.md). Runtime qualification remains NOT_RUN.
