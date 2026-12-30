// SPDX-License-Identifier: Apache-2.0


task automatic transfer_block(
  input int unsigned mode, lanes, bits_per_word, lsb_first, read_index, dummy,
  inout logic [31:0] words[$],
  input logic [31:0] masks[$],
  output logic [31:0] responses[$],
  output int unsigned status
);
  status=0; responses.delete();
  begin : execute_block
  int mask,index;
  logic [31:0] rxword;
  if(!words.size() || mode>3 || !(lanes inside {1,2,4,8}) ||
     !bits_per_word || bits_per_word>32 || bits_per_word%lanes) begin status=1; return; end
  mask=(1<<lanes)-1; sclk=mode[1]; tick(); cs_n=0;
  foreach(words[i]) begin
    if(i==read_index) begin
      dq_oe=0; repeat(dummy) begin tick(); sclk=!sclk; tick(); sclk=!sclk; end
    end
    dq_oe=lanes==1?1:(i>=read_index?0:mask); rxword=0;
    for(int j=0;j<bits_per_word;j+=lanes) begin
      index=lsb_first?j:bits_per_word-lanes-j;
      if(!mode[0]) dq_out=(words[i]>>index)&mask;
      tick(); sclk=!sclk;
      if(mode[0]) dq_out=(words[i]>>index)&mask;
      else rxword|=(lanes==1?{31'b0,dq_in[1]}:(dq_in&mask))<<index;
      tick(); sclk=!sclk;
      if(mode[0]) rxword|=(lanes==1?{31'b0,dq_in[1]}:(dq_in&mask))<<index;
    end
    responses.push_back(rxword);
  end
  tick(); cs_n=1; dq_oe=0; tick();
  end
endtask
