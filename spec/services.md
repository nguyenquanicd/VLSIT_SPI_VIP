# SPI sequenced operations

For independently configured rates, build p_phases with spi_service_types::phase_t. A phase contains lanes, DDR, direction, bit order, dummy edges and a byte queue.

## Example inside a UVM task

```systemverilog
spi_exchange_phases_seq s = new();
s.command.p_header='{8'h03,0,0,0};
s.command.p_command_width=1;
s.command.p_data_width=1;
s.command.p_reading=1;
s.command.p_payload='{0,0};
s.start(agent.sequencer);
```

[Service commands](../uvm/spi_services.svh)

| Sequence | Inputs | In/out | Outputs |
|---|---|---|---|
| spi_exchange_phases_seq | p_header, p_command_width, p_data_width, p_ddr, p_gap_edges, p_reading | p_payload | — |
| spi_transaction_seq | p_mode | p_phases | p_status |

## Dependent operations

Queue distinct spi_item instances or the corresponding command classes (replace the final _seq with _cmd) in spi_chain_seq.requests. The sequence locks the sequencer, clones each request and stores the completed copy in results. Override prepare_step to consume earlier results before sending the next request. first_error is zero based and defaults to −1. Set stop_on_error to zero to continue after a device error. Reset or watchdog abort always stops the chain.

Each service uses the existing active driver's hooks and watchdog. Configure all arguments explicitly. Use command.completion and command.status first. Output and in/out arguments may be stale after cancellation. Inspect protocol fields for device outcomes. Sequencer ownership does not imply a continuous chip select or a bus lock.


Runtime qualification remains deferred.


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

## Protection-aware erase planning

See [guarded_erase](guarded_erase.md) for strict rejection, optional skipping of locked sectors and register checks across bank boundaries.

## NOR deep power-down

See [timed sleep, release and signature reads](power.md) for the optional responder policy and nor_power controller service.

## Variable-length SPI words

See [word_stream](word_stream.md) for mixed widths, rates and directions within one CS interval. Qualification remains NOT_RUN.

## Selection trains

See [Queue SPI clock modes and mixed word and byte selections](selection_train.md). Runtime qualification remains NOT_RUN.

## Multiple chip selects

See [Route mixed SPI selections to individual devices and tag captured frames](multi_select.md). Runtime qualification remains NOT_RUN.

## Per-device NOR geometry

See [Keep SPI NOR discovery and erase geometry separate per chip select](device_geometry.md). Runtime qualification remains NOT_RUN.

## Per-selection timing

See [Schedule setup and hold timing per SPI chip selection](cs_timing.md). Runtime qualification remains NOT_RUN.

## Mixed byte and word phases

See [Combine SPI byte phases and arbitrary words under a single selection](mixed_words.md). Runtime qualification remains NOT_RUN.

## Trailing word-stream dummy edges

See [Emit released trailing SPI clock edges before chip deselection](trailing_dummy.md). Runtime qualification remains NOT_RUN.

## Stack-aware NOR resume

See [Resume selected levels of a NOR operation stack](resume_levels.md). Runtime qualification remains NOT_RUN.
