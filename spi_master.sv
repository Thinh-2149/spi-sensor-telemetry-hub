module spi_master (
  input logic clk, reset, start, miso,
  input logic [7:0] tx_data,
  output logic cs_n, sclk, mosi, busy, done,
  output logic [7:0] rx_data
);
  logic [7:0] transmit, received;
  logic [2:0] bit_index;
  logic finishing;

  always @(posedge clk) begin
    if (reset) begin
      cs_n <= 1; sclk <= 0; mosi <= 0; busy <= 0; done <= 0;
      rx_data <= 0; transmit <= 0; received <= 0; bit_index <= 0;
      finishing <= 0;
    end else begin
      done <= 0;
      if (!busy) begin
        if (start) begin
          transmit <= tx_data;
          bit_index <= 7;
          mosi <= tx_data[7];
          cs_n <= 0;
          busy <= 1;
        end
      end else if (finishing) begin
        cs_n <= 1;
        busy <= 0;
        done <= 1;
        rx_data <= received;
        finishing <= 0;
      end else if (!sclk) begin
        sclk <= 1;
        received[bit_index] <= miso;
      end else begin
        sclk <= 0;
        if (bit_index == 0) finishing <= 1;
        else begin
          bit_index <= bit_index - 1'b1;
          mosi <= transmit[bit_index-1'b1];
        end
      end
    end
  end
endmodule
