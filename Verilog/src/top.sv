`timescale 1ns / 1ps
`default_nettype none


module top(
    input wire clk, // 100mhz
    input wire [1:0] sw,
    output wire [9:0] led,
    input wire [1:0] ETH_RXD_0,
    input wire [1:0] ETH_RXD_1,
    output wire [1:0] ETH_TXD_0,
    output wire [1:0] ETH_TXD_1,
    output wire ETH_REFCLK,
    output wire ETH_TXEN_0,
    output wire ETH_TXEN_1,
    input wire ETH_CRSDV_0,
    input wire ETH_CRSDV_1,
    output wire ETH_RSTN
);

wire clk_50_mhz;
wire rst;
wire locked;
wire ref_clk;

clk_wiz_0 clk_wiz_0_i (
    .clk_in1(clk),
    .clk_out1(clk_50_mhz),
    .clk_out2(ref_clk),
    .reset(rst),
    .locked(locked)
);

assign ETH_REFCLK = ref_clk;

assign ETH_RSTN = locked;

assign led[0] = locked;

assign led[9:5] = 5'b0;
assign rst = sw[0];

// RMII interfaces
eth_RMII rmii_0();
eth_RMII rmii_1();

assign rmii_0.clk = clk_50_mhz;
assign rmii_1.clk = clk_50_mhz;

assign rmii_0.reset = rst;
assign rmii_1.reset = rst;

assign rmii_0.ETH_RXD = ETH_RXD_0;
assign rmii_1.ETH_RXD = ETH_RXD_1;

assign ETH_TXD_0  = rmii_0.ETH_TXD;
assign ETH_TXD_1  = rmii_1.ETH_TXD;

assign ETH_TXEN_0 = rmii_0.ETH_TXEN;
assign ETH_TXEN_1 = rmii_1.ETH_TXEN;

assign rmii_0.ETH_CRSDV = ETH_CRSDV_0;
assign rmii_1.ETH_CRSDV = ETH_CRSDV_1;

// Eth Stream
eth_stream eth_stream_0();
eth_stream eth_stream_1();

eth_switchport eth_switchport_0(
    .rmii(rmii_0),
    .tx(eth_stream_1.sink),
    .rx(eth_stream_0.source)
);

eth_switchport eth_switchport_1(
    .rmii(rmii_1),
    .tx(eth_stream_0.sink),
    .rx(eth_stream_1.source)
);

endmodule
