# SPI Sensor Telemetry Hub

[Interactive demo](https://thinh-2149.github.io/spi-sensor-telemetry-hub/) · [Verification runs](../../actions)

A programmable timer starts one SPI Mode 0 byte transfer. An 8-byte FIFO decouples sampling from UART 8N1 at five clocks per bit. APB address 0x00 sets the period, clamped to 18–80 ticks. Address 0x04 reads queue depth and sticky overflow; writing bit 4 clears overflow. The design uses synchronous active-high reset on the rising clock edge.

Reuses the RTL from [SPI Mode 0 Master](https://github.com/Thinh-2149/spi-mode-0-master), [Synchronous FIFO](https://github.com/Thinh-2149/8-entry-sync-fifo), and [UART 8N1](https://github.com/Thinh-2149/uart-8n1-transceiver) with local module names.

## Block diagram

```mermaid
flowchart LR
  A["APB sample timer"]
  B["SPI capture"]
  C["8-byte FIFO"]
  D["UART output"]
  A --> B --> C --> D
```

## Signal interface

| Signal | Direction | Behavior |
| --- | --- | --- |
| miso | Input | Sensor data |
| cs_n, sclk, mosi | Output | SPI select, clock and transmit data |
| uart_tx | Output | Serial 8N1 stream |
| psel, penable, pwrite, paddr, pwdata | Input | APB request |
| prdata, pready, pslverr, overflow | Output | Readback and status |

## Verification

End-to-end sensor byte, ordered UART delivery, deliberate queue overflow and software clear.

The live demo uses an interactive browser model. Its recorded testbench sample table uses the Icarus Verilog VCD. GitHub Actions retains the full VCD, sample JSON, and Yosys synthesis log.

## Reproduce locally

With Icarus Verilog, Yosys and Node.js installed, run the following from this directory.

```sh
iverilog -g2012 -s test -o simulation rtl.sv spi_master.sv sync_fifo.sv uart_8n1.sv test.sv
vvp simulation
yosys -p 'read_verilog -sv rtl.sv spi_master.sv sync_fifo.sv uart_8n1.sv; synth -top circuit; check -assert; stat'
node build.cjs
```

Open `dist/index.html` to see the demo with recorded RTL samples. The checked-in `index.html` also opens offline.

## Day 10 · FIFO full regression

[View the verified trace](https://thinh-2149.github.io/spi-sensor-telemetry-hub/experiments/day-10/)
