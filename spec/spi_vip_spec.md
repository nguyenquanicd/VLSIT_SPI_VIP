# SPI / QSPI / OSPI legacy single-request contract

Mode 0, MSB first, 8-bit full-duplex SPI or half-duplex quad/octal data. Single-request API excludes Modes 1–3, flash command policy and DDR.

Drive pins (name and optional width) — cs_n sclk dq_out:8 dq_oe:8. Sense pins — dq_in:8.
Request fields — data:8 width_sel:2 read_en. Default example — `data=165;`.

Supply clk and active-low rst_n. The active driver begins on falling edges. One tick is one clk period. Configure serial timing through clk and the fields above. Use one clock period per CAN or USB bit and two per SPI or I2S bit. Connect split output enables to external pad logic. A low-drive request on an open-drain bus pulls the line low, otherwise release it. Bind passive observations to the corresponding interface pins externally.

The sequence retains the request object. Inspect its aborted flag and 32-bit result after completion. The result holds read samples for implemented read paths. Unsupported responses are outside this draft. The monitor publishes one sample per rising edge outside reset. Coverage samples the low bit of cs_n and dq_in. The assertion in requirements.csv is a proposed check only.

No approved baseline. Specification intake, protocol and independent DUT research, trace planning, architecture review and qualification remain pending.

See [block transfers](block_api.md) for extended behavior.
