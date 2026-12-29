`timescale 1ns / 1ps
`default_nettype none

// Sink asserts ready to recieve the next byte
interface eth_stream;

    logic        frame_available;
    logic [10:0] frame_length;

    logic [7:0]  data;
    logic        valid;
    logic        ready;

    modport source (
        output frame_available,
        output frame_length,
        output data,
        output valid,
        input  ready
    );

    modport sink (
        input  frame_available,
        input  frame_length,
        input  data,
        input  valid,
        output ready
    );

endinterface // eth_stream
