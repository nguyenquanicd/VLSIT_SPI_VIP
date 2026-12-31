class spi_item extends uvm_sequence_item;
  `uvm_object_utils(spi_item)
  rand bit [7:0] data;
  rand bit [1:0] width_sel;
  rand bit read_en;
  logic [31:0] result;
  typedef enum {NO_FAULT,UNKNOWN_CLOCK} injection_e;
   injection_e inj=NO_FAULT;
   string exp_chk_id;
   bit aborted;
  bit extended_mode;
  logic [31:0] words[$], masks[$], responses[$];
  int unsigned status;
  int target_device=-1;
  int unsigned opt_mode = 0;
  int unsigned opt_lanes = 1;
  int unsigned opt_bits_per_word = 8;
  int unsigned opt_lsb_first = 0;
  int unsigned opt_read_index = '1;
  int unsigned opt_dummy = 0;
  typedef enum {OK,ERROR,ABORTED_BY_RESET,TIMEOUT} completion_e;
  completion_e completion;
  time started,finished;
  virtual function void do_copy(uvm_object rhs);
    spi_item source;
    if(!$cast(source,rhs) || source==null) begin
      `uvm_fatal("COPY","Unexpected transaction type")
      return;
    end
    super.do_copy(rhs);
    inj=source.inj; exp_chk_id=source.exp_chk_id;
    data=source.data;
    width_sel=source.width_sel;
    read_en=source.read_en;
    result=source.result;
    aborted=source.aborted;
    extended_mode=source.extended_mode;
    words=source.words;
    masks=source.masks;
    responses=source.responses;
    status=source.status;
    target_device=source.target_device;
    opt_mode=source.opt_mode;
    opt_lanes=source.opt_lanes;
    opt_bits_per_word=source.opt_bits_per_word;
    opt_lsb_first=source.opt_lsb_first;
    opt_read_index=source.opt_read_index;
    opt_dummy=source.opt_dummy;
    completion=source.completion;
    started=source.started;
    finished=source.finished;
  endfunction
  virtual function bit do_compare(uvm_object rhs,uvm_comparer comparer);
    spi_item other;
    if(!$cast(other,rhs) || other==null) return 0;
    if(extended_mode!=other.extended_mode || target_device!==other.target_device) return 0;
    if(extended_mode) begin
      if(words!==other.words) return 0;
      if(masks!==other.masks) return 0;
      if(responses!==other.responses) return 0;
      if(opt_mode!==other.opt_mode) return 0;
      if(opt_lanes!==other.opt_lanes) return 0;
      if(opt_bits_per_word!==other.opt_bits_per_word) return 0;
      if(opt_lsb_first!==other.opt_lsb_first) return 0;
      if(opt_read_index!==other.opt_read_index) return 0;
      if(opt_dummy!==other.opt_dummy) return 0;
    end else begin
      if(data!==other.data) return 0;
      if(width_sel!==other.width_sel) return 0;
      if(read_en!==other.read_en) return 0;
      if(result!==other.result) return 0;
    end
    return 1;
  endfunction
  virtual function string convert2string();
    string text; text="spi_item";
    text={text,$sformatf(" data=%0h",data)};
    text={text,$sformatf(" width_sel=%0h",width_sel)};
    text={text,$sformatf(" read_en=%0h",read_en)};
    text={text,$sformatf(" result=%0h",result)};
    text={text,$sformatf(" aborted=%0h",aborted)};
    text={text,$sformatf(" extended_mode=%0h",extended_mode)};
    foreach(words[i]) text={text,$sformatf(" words[%0d]=%0h",i,words[i])};
    foreach(masks[i]) text={text,$sformatf(" masks[%0d]=%0h",i,masks[i])};
    foreach(responses[i]) text={text,$sformatf(" responses[%0d]=%0h",i,responses[i])};
    text={text,$sformatf(" status=%0h target_device=%0d",status,target_device)};
    text={text,$sformatf(" opt_mode=%0h",opt_mode)};
    text={text,$sformatf(" opt_lanes=%0h",opt_lanes)};
    text={text,$sformatf(" opt_bits_per_word=%0h",opt_bits_per_word)};
    text={text,$sformatf(" opt_lsb_first=%0h",opt_lsb_first)};
    text={text,$sformatf(" opt_read_index=%0h",opt_read_index)};
    text={text,$sformatf(" opt_dummy=%0h",opt_dummy)};
    text={text,$sformatf(" completion=%0h",completion)};
    text={text,$sformatf(" started=%0h",started)};
    text={text,$sformatf(" finished=%0h",finished)};
    return text;
  endfunction
  virtual function void do_record(uvm_recorder recorder);
    super.do_record(recorder);
    recorder.record_field("data",data,$bits(data),UVM_HEX);
    recorder.record_field("width_sel",width_sel,$bits(width_sel),UVM_HEX);
    recorder.record_field("read_en",read_en,$bits(read_en),UVM_HEX);
    recorder.record_field("result",result,$bits(result),UVM_HEX);
    recorder.record_field("aborted",aborted,$bits(aborted),UVM_HEX);
    recorder.record_field("extended_mode",extended_mode,$bits(extended_mode),UVM_HEX);
    foreach(words[i]) recorder.record_field($sformatf("words[%0d]",i),words[i],$bits(words[i]),UVM_HEX);
    foreach(masks[i]) recorder.record_field($sformatf("masks[%0d]",i),masks[i],$bits(masks[i]),UVM_HEX);
    foreach(responses[i]) recorder.record_field($sformatf("responses[%0d]",i),responses[i],$bits(responses[i]),UVM_HEX);
    recorder.record_field("status",status,$bits(status),UVM_HEX);
    recorder.record_field("target_device",target_device,32,UVM_DEC);
    recorder.record_field("opt_mode",opt_mode,$bits(opt_mode),UVM_HEX);
    recorder.record_field("opt_lanes",opt_lanes,$bits(opt_lanes),UVM_HEX);
    recorder.record_field("opt_bits_per_word",opt_bits_per_word,$bits(opt_bits_per_word),UVM_HEX);
    recorder.record_field("opt_lsb_first",opt_lsb_first,$bits(opt_lsb_first),UVM_HEX);
    recorder.record_field("opt_read_index",opt_read_index,$bits(opt_read_index),UVM_HEX);
    recorder.record_field("opt_dummy",opt_dummy,$bits(opt_dummy),UVM_HEX);
    recorder.record_field("completion",completion,$bits(completion),UVM_HEX);
    recorder.record_field("started",started,$bits(started),UVM_HEX);
    recorder.record_field("finished",finished,$bits(finished),UVM_HEX);
  endfunction
  function new(string name="spi_item");
    super.new(name);
    data=165;
  endfunction
endclass

class spi_sample extends uvm_sequence_item;
  int unsigned selected_device;
  `uvm_object_utils(spi_sample)
  logic cs_n;
  logic sclk;
  logic [7:0] dq_out;
  logic [7:0] dq_oe;
  logic [7:0] dq_in;
  time stamp;
  function new(string name="spi_sample"); super.new(name); endfunction
endclass
