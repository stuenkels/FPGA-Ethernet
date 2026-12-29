`timescale 1ns / 1ps
`default_nettype none

// Define an RMII interface to carry RMII signals
// Switchport is passed an eth_RMII, it then sends
// tx and rx modports to the transmitter and reciever
interface eth_RMII;

    logic        clk;
    logic        reset;
    logic [1:0]  ETH_RXD;
    logic [1:0]  ETH_TXD;
    logic        ETH_TXEN;
    logic        ETH_CRSDV;

    modport tx (
        input  clk,
        input  reset,
        output ETH_TXD,
        output ETH_TXEN
    );

    modport rx (
        input clk,
        input reset,
        input ETH_RXD,
        input ETH_CRSDV
    );

endinterface
