class spi_seq extends uvm_sequence #(spi_item);
  `uvm_object_utils(spi_seq)
  spi_item transaction;
  function new(string name="spi_seq"); super.new(name); endfunction
  task body();
    if(transaction==null) transaction=spi_item::type_id::create("transaction");
    start_item(transaction); finish_item(transaction);
  endtask
endclass
