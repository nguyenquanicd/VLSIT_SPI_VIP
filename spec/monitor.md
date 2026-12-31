# SPI / QSPI / OSPI · Chip-select frames with per-phase formats

## Usage

One record covers a CS assertion. words, returned and enables store packed outbound, inbound and enable bytes. valid_bits records the sampled length including any partial byte. Single-lane input uses DQ1.

Connect agent.monitor.transfers to a subscriber of spi_transfer. The existing samples port continues to publish spi_sample on the reference clock. Set cfg.en_monitor_ap to zero to suppress decoded publication. cfg.en_cov controls pin coverage construction and cfg.trace_en enables transaction logging.

The monitor holds an objection while a transfer is open. Its outstanding_ap publishes the current count, and in_reset records sampled reset state. cfg.drain_time_ns adds phase drain time. cfg.decode_limit defaults to 200000 sample clocks and zero disables expiration. Expiration flushes partial records with malformed set. Sampled reset publishes unfinished records with aborted_by_reset set before clearing the decoder.

For serial links choose a reference rate that resolves every protocol transition. Only the fields visible at sampled edges can be reconstructed.

The base driver calls item_done at completion, including cancellation. The completion enum distinguishes OK, ERROR, ABORTED_BY_RESET and TIMEOUT. The existing status is the BFM return code. Subclasses can override pre_drive, post_drive and post_observe. Payload comparison excludes timing, completion and diagnostic metadata. All scalar and queue payload fields retain physical positions. For a list of fields consult do_compare in the item and monitor sources.

Each published object is a new observation. Call clone() before retaining or modifying a received transaction.

## Integration

Set monitor_mode, monitor_lanes, monitor_lsb and monitor_ddr. For mixed commands populate phases with lanes, bytes, dummy_edges, ddr and lsb in bus order. Zero bytes extends the final phase through CS release.

Use sim/spi_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [uvm/spi_agent.svh](../uvm/spi_agent.svh)
- [uvm/spi_cfg.svh](../uvm/spi_cfg.svh)
- [uvm/spi_driver.svh](../uvm/spi_driver.svh)
- [uvm/spi_item.svh](../uvm/spi_item.svh)
- [uvm/spi_monitor.svh](../uvm/spi_monitor.svh)

See [target behavior](peer_modes.md), [combined transfers](combinations.md), [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — SPI SDR/DDR and generic NOR stimulus profile. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## Phase completion and bit tails

With a configured phase list, missing phases and extra sampled data mark the transaction malformed. For unphased bit-oriented transfers set allow_partial_byte to accept a short final byte. valid_bits counts meaningful data bits. An unknown clock during chip selection is malformed.


## SPI mixed-rate phase plans

See [timing, ownership and UVM example](serial_timing.md).


## Banked NOR

See [bank selection, transfer splitting and passive decoding](banks.md).

## SPI word plans

Use [post_words and set_words](word_stream.md#responder-and-passive-monitor) for non-byte-aligned words, serial duplex and shared DQ0 reads. Byte and word plans share a FIFO. Use the posting tasks to access the updated mailbox. Runtime qualification remains NOT_RUN.

## Selection trains

See [Queue SPI clock modes and mixed word and byte selections](selection_train.md). Runtime qualification remains NOT_RUN.

## Multiple chip selects

See [Route mixed SPI selections to individual devices and tag captured frames](multi_select.md). Runtime qualification remains NOT_RUN.

## Trailing word-stream dummy edges

See [Emit released trailing SPI clock edges before chip deselection](trailing_dummy.md). Runtime qualification remains NOT_RUN.
