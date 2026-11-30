module test;
    reg clk=0,reset=1,miso=0,psel=0,penable=0,pwrite=0;
    reg [3:0] paddr=0;
    reg [7:0] pwdata=0;
    wire cs_n,sclk,mosi,uart_tx,pready,pslverr,overflow;
    wire [7:0] prdata;
    circuit dut(.*);
    wire uart_valid, uart_error;
    wire [7:0] decoded;
    uart_8n1 #(.CLOCKS_PER_BIT(5)) monitor(.clk(clk),.reset(reset),.send(1'b0),
        .rx(uart_tx),.data_in(8'd0),.tx(),.tx_busy(),.rx_valid(uart_valid),.framing_error(uart_error),.data_out(decoded));
    always #5 clk=~clk;
    task tick; begin @(posedge clk); #1; end endtask
    reg [7:0] sensor=8'h3c;
    integer sensor_bit=7, captures=0, receives=0;
    reg [7:0] queued [0:239];
    always @(negedge cs_n) begin sensor_bit=7; miso=sensor[7]; end
    always @(negedge sclk) if(!cs_n && sensor_bit>0) begin sensor_bit=sensor_bit-1; miso=sensor[sensor_bit]; end
    always @(posedge cs_n) if(!reset) sensor=sensor+8'd13;
    always @(posedge clk) if(!reset) begin
        if(dut.spi_done && (!dut.fifo_full || dut.pop)) begin
            queued[captures]=dut.spi_byte; captures=captures+1;
        end
        if(uart_valid) begin
            if(receives>=captures || decoded!==queued[receives]) $fatal(1,"UART FIFO order");
            if(receives==0 && decoded!==8'h3c) $fatal(1,"First sensor byte");
            receives=receives+1;
        end
        if(uart_error || dut.count>8) $fatal(1,"Hub frame or queue error");
    end
    task configure(input [3:0] address,input [7:0] value);
        begin psel=1; pwrite=1; penable=0; paddr=address; pwdata=value; tick;
            penable=1; tick; psel=0; penable=0; pwrite=0; end
    endtask
    integer i;
    initial begin
        $dumpfile("trace.vcd"); $dumpvars(0,test);
        tick; reset=0;
        for(i=0;i<150;i=i+1) tick;
        if(receives<1 || overflow) $fatal(1,"Slow samples should reach UART");
        configure(0,18);
        for(i=0;i<420;i=i+1) tick;
        if(!overflow || receives<5) $fatal(1,"Overflow under load");
        configure(0,80);
        for(i=0;i<650;i=i+1) tick;
        configure(4,16);
        if(overflow) $fatal(1,"Clear sticky bit");
        $display("PASS SPI to UART end-to-end with deliberate overflow"); $finish;
    end
endmodule
