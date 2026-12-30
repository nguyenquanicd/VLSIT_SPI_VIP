// SPDX-License-Identifier: Apache-2.0

interface spi_dqs_if(input logic dqs,input logic [7:0] dq);
  timeunit 1ns; timeprecision 1ps;
  int selected=-1;
  realtime skew_ns=0;
  // Request identical training data once at each tap.
  event request_training;
  task automatic calibrate(input byte unsigned pattern[$],input int taps,
     input realtime step_ns,timeout_ns);
    int run,longest;
    bit valid,complete;
    selected=-1; run=0; longest=0;
    if(!pattern.size() || taps<1 || step_ns<=0 || timeout_ns<=0) return;
    for(int i=0;i<taps;i++) begin
      valid=1; complete=0;
      fork
        begin
          ->request_training;
          foreach(pattern[j]) begin
            @(dqs); if(i) #(i*step_ns);
            if(dq!==pattern[j]) valid=0;
          end
          complete=1;
        end
        #(timeout_ns);
      join_any
      disable fork;
      run=(valid && complete)?run+1:0;
      if(run>longest) begin longest=run; selected=i-run/2; end
    end
    if(selected>=0) skew_ns=selected*step_ns;
  endtask
  task automatic receive(input int n,output logic [7:0] bytes[$]);
    bytes.delete();
    if(selected<0) $fatal(1,"DQS uncalibrated");
    repeat(n) begin @(dqs); if(skew_ns>0) #(skew_ns); bytes.push_back(dq); end
  endtask
endinterface
