# SPI / QSPI / OSPI responder

Configurable SPI target, opcode dispatch, multi-lane turnaround, dummy edges and optional double-edge transfers.

## Connection

Compile sim/spi_vip.f with UVM. Use spi_responder_if on the peer side and connect external pins by name. clk is the reference clock and rst_n is asynchronous active low. The spi_responder component in spi_vip_pkg is a separate active component. Do not attach another active driver to its outputs. For non-default interface parameters, call serve directly from the testbench instead of using the default-width component.

~~~systemverilog
// In the build phase of an environment that owns a virtual interface named bus
uvm_config_db #(virtual spi_responder_if)::set(this,"peer","vif",bus);
peer = spi_vip_pkg::spi_responder::type_id::create("peer",this);
~~~

Declare peer as spi_vip_pkg::spi_responder. The enclosing test owns phase objections. In UVM, subscribe to peer.observed. In direct mode, fork bus.serve() once and consume bus.requests directly. Do not use both consumers concurrently.

## Response policy

Use spi_responder_pkg::packet for exchanges. The fields data, mask and side are 32-bit queues. Transfer ownership after posting. The default next_reply policy consumes a preloaded bus.replies entry or returns an empty zero-delay packet. Set blocking_reply only when a policy is ready to supply packets before their deadline. Missing data reads as zero. A reset cancels the in-flight task. Legacy queue contents persist by default. Set flush_on_reset to discard stale policy entries.

Use lane counts 1, 2, 4 or 8. Preload before CS. Mode bit 0 selects CPHA. CPOL follows the external idle clock. Response byte indexing includes the opcode slot. In DDR mode sample both edges.

## Limits

Supply a JESD216 basic parameter image for automatic geometry. Configure bank select and readback for 32-bit or 40-bit banked addressing. Device-specific protection and timing need part data. See [extension API](extensions.md) for details. No qualification results.

## Companion API

Use exchange_phases(header,command_width,data_width,ddr,gap_edges,payload,reading) for a mode-0 SDR header followed by SDR or DDR payload. Set target turnaround and lane counts to match.

Use standalone interface tasks only with the corresponding driver quiescent, reset released and an external timeout. Do not run a second service loop on the same pins.


## Extended profile

[Opt-in serial NOR policy and sampled DQS training](extensions.md). The extended profile documents optional modes beyond the baseline above. Verification is deferred.


## SFDP image streaming and NOR opcode remapping

See the [profile API and configuration](profiles.md). Runtime qualification is deferred.


## Independent NOR address, dummy and payload phases

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## Phase-specific SPI rates with SFDP-derived NOR geometry

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## NOR program and erase protection with sticky status

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.


## Opcode-specific payloads

In generic mode a normal response is selected at CS assertion. The first received byte selects an optional override starting at byte index one. Include the opcode slot in the override. With blocking_reply enabled preload the initial response too. Flash mode uses the built-in operation table independently.

Call peer.post_key(key,response) or bus.post_key(key,response) before the selection point. Each key has its own FIFO. The call stores a packet copy. One matching selection consumes one entry. A keyed response does not create a reactive handshake. Configure blocking_reply only if the normal fallback packet can be provided in time.

### Reset and ownership

Each observation is a packet snapshot with a monotonically increasing ticket and the current reset epoch. The UVM post method copies its argument. Configure flush_on_reset before service to discard pending requests and queued responses at an asserted reset during service. This includes any keyed policies, AXI read replies, UART mirror or USB endpoint queues present in this interface. Configuration tables and mapped storage remain separate. The default retains queued traffic. Direct users can call discard_queued while service is quiescent. Runtime qualification remains deferred.


## SPI mixed-rate phase plans

See [timing, ownership and UVM example](serial_timing.md).


## Banked NOR

See [bank selection, transfer splitting and passive decoding](banks.md).

## Interruptible NOR operations

See [program and erase suspend, reads and resume](suspend.md).

## Nested NOR operations

See [suspended parents, bank isolation and nested writes](nesting.md).

## Sector maps

See [SFDP discovery and erase planning](sector_map.md) for mixed-region flash, configuration reads and exact erase ranges.

## NOR protection

See [register-controlled protection](protection.md) for absolute and complemented regions, masked writes and freeze behavior.

## NOR deep power-down

See [timed sleep, release and signature reads](power.md) for the optional responder policy and nor_power controller service.

## SPI word plans

Use [post_words and set_words](word_stream.md#responder-and-passive-monitor) for non-byte-aligned words, serial duplex and shared DQ0 reads. Byte and word plans share a FIFO. Use the posting tasks to access the updated mailbox. Runtime qualification remains NOT_RUN.

## Mixed byte and word phases

See [Combine SPI byte phases and arbitrary words under a single selection](mixed_words.md). Runtime qualification remains NOT_RUN.
