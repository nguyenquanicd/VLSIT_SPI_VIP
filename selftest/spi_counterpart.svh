// Expected constructor values only. No DUT behavior.
class spi_counterpart;
  static function bit matches(input spi_item item);
    return {item.data, item.width_sel, item.read_en} === 11'd1320;
  endfunction
endclass
