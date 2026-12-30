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


task automatic exchange_phases(input byte unsigned header[$],input int unsigned command_width,
  input int unsigned data_width,input bit ddr,input int unsigned gap_edges,
  inout byte unsigned payload[$],input bit reading);
  int m;
  if(!(command_width inside {1,2,4,8}) || !(data_width inside {1,2,4,8})) $fatal(1,"SPI lanes");
  tick(); sclk=0; cs_n=0;
  m=(1<<command_width)-1; dq_oe=m;
  foreach(header[i]) for(int k=8-command_width;k>=0;k-=command_width) begin
    dq_out=(header[i]>>k)&m; tick(); sclk=1; tick(); sclk=0;
  end
  dq_oe=0; repeat(gap_edges) begin tick(); sclk=!sclk; end
  m=(1<<data_width)-1; dq_oe=reading?0:m;
  foreach(payload[i]) begin
    if(reading) payload[i]=0;
    for(int k=8-data_width;k>=0;k-=data_width) begin
      dq_out=(payload[i]>>k)&m; tick(); sclk=!sclk;
      if(reading) payload[i]|=(data_width==1?int'(dq_in[1]):(dq_in&m))<<k;
      if(!ddr) begin tick(); sclk=!sclk; end
    end
  end
  tick(); cs_n=1; dq_oe=0; sclk=0;
endtask
