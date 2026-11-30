module circuit (
    input wire clk, reset, miso,
    output wire cs_n, sclk, mosi, uart_tx,
    input wire psel, penable, pwrite,
    input wire [3:0] paddr,
    input wire [7:0] pwdata,
    output reg [7:0] prdata,
    output wire pready, pslverr,
    output reg overflow
);
    reg [7:0] period, countdown;
    wire spi_busy, spi_done, fifo_valid, fifo_full, fifo_empty, uart_busy;
    wire [7:0] spi_byte, fifo_byte;
    wire [3:0] count;
    wire start_sample=countdown==1 && !spi_busy;
    wire pop=!uart_busy && !fifo_valid && !fifo_empty;
    wire write_access=pready && pwrite && !pslverr;
    wire write_period=write_access && paddr==0;
    wire [7:0] new_period=pwdata<18?8'd18:pwdata>80?8'd80:pwdata;
    assign pready=psel && penable;
    assign pslverr=pready && paddr!=0 && paddr!=4;

    spi_master spi(.clk(clk),.reset(reset),.start(start_sample),.miso(miso),
        .tx_data(8'd0),.cs_n(cs_n),.sclk(sclk),.mosi(mosi),
        .busy(spi_busy),.done(spi_done),.rx_data(spi_byte));
    sync_fifo fifo(.clk(clk),.reset(reset),.push(spi_done),.pop(pop),.data_in(spi_byte),
        .data_out(fifo_byte),.read_valid(fifo_valid),.empty(fifo_empty),.full(fifo_full),.count(count));
    uart_8n1 #(.CLOCKS_PER_BIT(5)) uart(.clk(clk),.reset(reset),.send(fifo_valid),.rx(1'b1),
        .data_in(fifo_byte),.tx(uart_tx),.tx_busy(uart_busy),.rx_valid(),.framing_error(),.data_out());

    always @* begin
        case(paddr)
            0: prdata=period;
            4: prdata={3'b0,overflow,count};
            default: prdata=0;
        endcase
    end
    always @(posedge clk) begin
        if(reset) begin period<=56; countdown<=56; overflow<=0; end
        else begin
            if(write_period) begin period<=new_period; countdown<=new_period; end
            else if(countdown==1) countdown<=period;
            else countdown<=countdown-1'b1;
            if(spi_done && fifo_full && !pop) overflow<=1;
            else if(write_access && paddr==4 && pwdata[4]) overflow<=0;
        end
    end
endmodule
