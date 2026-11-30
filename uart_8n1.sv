module uart_8n1 #(
  parameter integer CLOCKS_PER_BIT = 8
) (
  input logic clk, reset, send, rx,
  input logic [7:0] data_in,
  output logic tx, tx_busy, rx_valid, framing_error,
  output logic [7:0] data_out
);
  localparam integer TIMER_WIDTH = $clog2(CLOCKS_PER_BIT);
  logic [TIMER_WIDTH-1:0] tx_timer, rx_timer;
  logic [3:0] tx_index;
  logic [2:0] rx_index;
  logic [9:0] frame;
  logic [7:0] rx_shift;
  logic rx_meta, rx_sync;
  localparam [1:0] IDLE=0, START=1, DATA=2, STOP=3;
  logic [1:0] rx_state;

  assign tx = tx_busy ? frame[tx_index] : 1'b1;

  always @(posedge clk) begin
    if (reset) begin
      tx_busy <= 0; tx_timer <= 0; tx_index <= 0; frame <= '1;
    end else if (!tx_busy) begin
      if (send) begin
        frame <= {1'b1, data_in, 1'b0};
        tx_index <= 0;
        tx_timer <= CLOCKS_PER_BIT-1;
        tx_busy <= 1;
      end
    end else if (tx_timer != 0) begin
      tx_timer <= tx_timer - 1'b1;
    end else if (tx_index == 9) begin
      tx_busy <= 0;
    end else begin
      tx_index <= tx_index + 1'b1;
      tx_timer <= CLOCKS_PER_BIT-1;
    end
  end

  always @(posedge clk) begin
    if (reset) begin
      rx_meta <= 1; rx_sync <= 1; rx_state <= IDLE;
      rx_timer <= 0; rx_index <= 0; rx_shift <= 0;
      data_out <= 0; rx_valid <= 0; framing_error <= 0;
    end else begin
      rx_meta <= rx;
      rx_sync <= rx_meta;
      rx_valid <= 0;
      framing_error <= 0;
      case (rx_state)
        IDLE: if (!rx_sync) begin
          rx_timer <= CLOCKS_PER_BIT/2-1;
          rx_state <= START;
        end
        START: if (rx_timer != 0) rx_timer <= rx_timer - 1'b1;
               else if (rx_sync) rx_state <= IDLE;
               else begin
                 rx_timer <= CLOCKS_PER_BIT-1; rx_index <= 0; rx_state <= DATA;
               end
        DATA: if (rx_timer != 0) rx_timer <= rx_timer - 1'b1;
              else begin
                rx_shift[rx_index] <= rx_sync;
                rx_timer <= CLOCKS_PER_BIT-1;
                rx_index <= rx_index + 1'b1;
                if (rx_index == 7) rx_state <= STOP;
              end
        STOP: if (rx_timer != 0) rx_timer <= rx_timer - 1'b1;
              else begin
                if (rx_sync) begin data_out <= rx_shift; rx_valid <= 1; end
                else framing_error <= 1;
                rx_state <= IDLE;
              end
      endcase
    end
  end
endmodule
