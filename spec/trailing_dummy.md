# Trailing word-stream dummy edges

For clocks after the last data word, end the word plan with a one-lane entry of width zero, direction zero and a positive gap. The final entry carries no transmit or reply chunks. It can also be the sole entry for a selection with clocks and no data. Other words retain their positive-width requirements.

The controller holds CS asserted, releases its data outputs and toggles SCLK once per requested edge. Additional CS hold timing still applies after these edges. A terminal entry contributes an empty interval to the receive offsets and a zero fault flag. The responder counts the planned trailing edges as part of the frame. The monitor flags an early release, unexpected extra edges or an active controller drive during the gap.

The byte-phase composer converts an isolated dummy-only trailing phase into the terminal entry. If more byte phases are appended later, its pending edge count moves to the gap ahead of the next data word. Pass the resulting plan unchanged to the controller, responder and passive monitor.

The example emits five released edges after a custom-width DDR word under the same chip selection.


~~~systemverilog

  import spi_vip_pkg::*;
  import spi_service_types::*;
  task automatic trailing_clocks(spi_agent agent,spi_responder peer,spi_cfg cfg);
    spi_word_stream_seq seq=new();
    phase_t command,tail;
    word_t plan[$],body_word;
    logic [31:0] tx[$];
    command.lanes=1; command.bytes='{8'heb};
    if(!append_phase_words('{command},plan,tx)) return;
    body_word.lanes=4; body_word.width=20; body_word.direction=0; body_word.ddr=1;
    plan.push_back(body_word);
    tx.push_back(32'h13579);
    tail.lanes=1; tail.dummy_edges=5;
    if(!append_phase_words('{tail},plan,tx)) return;
    seq.command.p_mode=3;
    if(!seq.command.set_words(plan,tx)) return;
    peer.post_words(plan,3);
    if(!cfg.queue_words(3,plan)) return;
    seq.start(agent.sequencer);
  endtask

~~~


Runtime qualification remains NOT_RUN.
