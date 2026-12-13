
`timescale 1ns/1ps
module tb;
 reg clk=0,reset=1,miso=0,psel=0,penable=0,pwrite=0;
 reg [3:0] paddr=4;
 reg [7:0] pwdata=0;
 wire cs_n,sclk,mosi,uart_tx,pready,pslverr,overflow;
 wire [7:0] prdata;
 circuit dut(.*);
 wire uart_valid,uart_error;
 wire [7:0] decoded;
 uart_8n1 #(.CLOCKS_PER_BIT(5)) monitor(.clk(clk),.reset(reset),.send(1'b0),
     .rx(uart_tx),.data_in(8'd0),.tx(),.tx_busy(),.rx_valid(uart_valid),.framing_error(uart_error),.data_out(decoded));
 always #5 clk=~clk;
 reg [7:0] sensor=8'h3c, offered=8'h3c;
 integer bit_index=7;
 integer accepted=0,popped=0,received=0,dropped=0,started=0;
 reg [7:0] queue[0:1023];
 reg sticky=0;
 reg draining;
 integer sc=0, cycle=0, checks=0, i;
 always @(negedge cs_n) if(!reset) begin
   offered=sensor;bit_index=7;miso=sensor[7];started=started+1;
 end
 always @(negedge sclk) if(!cs_n && bit_index>0)begin bit_index=bit_index-1;miso=sensor[bit_index];end
 always @(posedge cs_n) if(!reset) sensor=sensor+8'd13;
 always @(posedge clk) begin
   if(reset)begin accepted=0;popped=0;received=0;dropped=0;sticky=0;end
   else begin
     if(dut.spi_done) begin
       if(dut.spi_byte!==offered)$fatal(1,"SPI sensor payload");
       if(accepted-popped==8 && !dut.pop) begin dropped=dropped+1;sticky=1;end
       else begin queue[accepted]=offered;accepted=accepted+1;end
     end else if(pready && pwrite && paddr==4 && pwdata[4])sticky=0;
     if(dut.pop)popped=popped+1;
     if(uart_valid)begin
       if(received>=popped || decoded!==queue[received])$fatal(1,"FIFO/UART order or duplication");
       received=received+1;
     end
     if(uart_error)$fatal(1,"UART decode");
   end
 end
 task tick;
 begin
   @(posedge clk);#1;
   if(!reset)begin
    if(dut.count!==accepted-popped || dut.count>8 || overflow!==sticky)$fatal(1,"Occupancy or sticky overflow");
    if(paddr==4 && prdata!=={3'b0,overflow,dut.count})$fatal(1,"APB status readback");
    $display("ROW %0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",sc,cycle,started%256,accepted%256,received%256,dut.count,overflow,dropped%256);
    cycle=cycle+1;checks=checks+1;
   end
 end
 endtask
 task apb(input [3:0] address,input [7:0] value);
 begin
   psel=1;pwrite=1;penable=0;paddr=address;pwdata=value;tick();
   penable=1;tick();psel=0;penable=0;pwrite=0;paddr=4;
 end
 endtask
 task clocks(input integer n);
   integer j;
   begin for(j=0;j<n;j=j+1)tick();end
 endtask
 initial begin
   $dumpfile("trace.vcd");$dumpvars(0,tb);
   for(sc=0;sc<3;sc=sc+1)begin
     reset=1;tick();sensor=8'h3c;started=0;cycle=0;reset=0;
     if(sc==0)begin
       clocks(290);
       if(received<3 || dropped!=0 || overflow)$fatal(1,"Nominal throughput");
     end else begin
       apb(0,18);clocks(620);
       if(!overflow || dropped<1 || received<5 || accepted<8)$fatal(1,"Forced overflow");
       if(sc==2)begin
         apb(0,80);clocks(1430);
         if(dut.count>2 || !overflow)$fatal(1,"Drained queue, sticky still set");
         apb(4,16);
         if(overflow)$fatal(1,"W1C clear");
         clocks(330);
         if(overflow)$fatal(1,"Overflow spuriously reasserted");
       end
     end
   end
   $display("PASS spi-hub-full-fifo-regression: %0d vectors",checks);
   $finish;
 end
endmodule
