`timescale 1ns / 1ps
`default_nettype none

module eth_reciever_tb;

logic       eth_clk;
logic       reset;
logic       phy_crsdv;
logic [1:0] phy_rxd;

wire  [7:0] rx_byte;
wire        rx_byte_valid;
wire        rx_start;
wire        rx_end;

eth_RMII rmii();

assign rmii.clk       = eth_clk;
assign rmii.reset     = reset;
assign rmii.ETH_CRSDV = phy_crsdv;
assign rmii.ETH_RXD   = phy_rxd;

eth_reciever dut (
    .rmii(rmii),
    .rx_byte(rx_byte),
    .rx_byte_valid(rx_byte_valid),
    .rx_start(rx_start),
    .rx_end(rx_end)
);

// 50mhz
localparam time CLK_PERIOD = 20ns;
localparam RST_COUNT = 10;

// Use tasks for easy checking of module
task automatic send_byte(input logic [7:0] data);
    for (int i = 0; i < 4; i++) begin
        @(negedge eth_clk);
        phy_crsdv = 1'b1;
        phy_rxd = data[i*2 +: 2];
    end
endtask

task automatic send_preamble();
    repeat (7) send_byte(8'h55);
    send_byte(8'hD5);
endtask

task automatic send_mac(input logic [47:0] mac);
    for (int i = 5; i >= 0; i--)
        send_byte(mac[i*8 +: 8]);
endtask

task automatic end_frame();
    @(negedge eth_clk);
    phy_crsdv = 1'b0;
    phy_rxd   = 2'b00;

    // Ethernet interpacket gap
    repeat (47) @(negedge eth_clk);
endtask


// Clock
always #(CLK_PERIOD/2) eth_clk = ~eth_clk;

initial begin
    // Initialize signals
    eth_clk   = 0;
    reset     = 1;
    phy_crsdv = 0;
    phy_rxd   = 0;

    // Reset DUT
    repeat (RST_COUNT) @(negedge eth_clk);
    reset = 0;

    // Allow DUT to settle
    repeat (5) @(negedge eth_clk);

    // Send Ethernet frame
    send_preamble();

    send_mac(48'hFFFFFFFFFFFF);
    send_mac(48'h020000000001);

    // EtherType
    send_byte(8'h08);
    send_byte(8'h00);

    // Payload
    repeat (46) send_byte(8'hAB);

    // Dummy FCS
    repeat (4) send_byte(8'h00);

    end_frame();

    // End simulation
    repeat (10) @(posedge eth_clk);
    $finish;
end
int received_bytes = 0;

// Self checking
always @(posedge eth_clk) begin
    if (rx_start)
        received_bytes = 0;

    if (rx_byte_valid)
        received_bytes++;

    if (rx_end) begin
        assert (received_bytes == 64)
            $display("PASS: Received 64 bytes");
        else
            $error("FAIL: Received %0d bytes", received_bytes);
    end
end

endmodule
`default_nettype wire
