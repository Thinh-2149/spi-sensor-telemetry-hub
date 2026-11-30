module sync_fifo (
  input logic clk, reset, push, pop,
  input logic [7:0] data_in,
  output logic [7:0] data_out,
  output logic read_valid, empty, full,
  output logic [3:0] count
);
  logic [7:0] storage [0:7];
  logic [2:0] read_pointer, write_pointer;
  wire take = pop && !empty;
  wire put = push && (!full || take);
  assign empty = count == 0;
  assign full = count == 8;

  always @(posedge clk) begin
    if (reset) begin
      read_pointer <= 0;
      write_pointer <= 0;
      count <= 0;
      data_out <= 0;
      read_valid <= 0;
    end else begin
      read_valid <= take;
      if (take) begin
        data_out <= storage[read_pointer];
        read_pointer <= read_pointer + 1'b1;
      end
      if (put) begin
        storage[write_pointer] <= data_in;
        write_pointer <= write_pointer + 1'b1;
      end
      case ({put, take})
        2'b10: count <= count + 1'b1;
        2'b01: count <= count - 1'b1;
        default: count <= count;
      endcase
    end
  end
endmodule
