`timescale 1ns / 1ps
`default_nettype none

// Contains a transmitter and reciever
// Logic to take packets from reciever and put them into
// a recieve fifo which can be read by another transmitter
module eth_switchport(
    // RMII Interface
    eth_RMII            rmii,

    // eth_stream source interface
    // Data from wire to fabric
    eth_stream.source   rx,

    // eth_stream sink interface
    // Data from fabric to wire
    eth_stream.sink     tx
);

logic wr_en;
logic [7:0] rx_byte;

logic rx_start; 
logic rx_end;

eth_reciever eth_reciever_i (
    .rmii(rmii), 
    .rx_byte(rx_byte),
    .rx_byte_valid(wr_en),
    .rx_start(rx_start),
    .rx_end(rx_end)
);

eth_transmitter eth_transmitter_i (
    .rmii(rmii),
    .tx(tx)
);

logic [10:0] rx_byte_counter;
logic [10:0] read_byte_counter;
wire metadata_fifo_rd_en;
wire data_fifo_rd_en;

assign data_fifo_rd_en = rx.valid && rx.ready;
assign metadata_fifo_rd_en = data_fifo_rd_en && (read_byte_counter == rx.frame_length - 1'b1);


// RX Counter bytes
always_ff @(posedge rmii.clk) begin
    if (rmii.reset)
        rx_byte_counter <= 0;

    else if (rx_start)
        rx_byte_counter <= 0;

    else if (wr_en)
        rx_byte_counter <= rx_byte_counter + 1'b1;
end

// Read Counter bytes
always_ff @(posedge rmii.clk) begin
    if (rmii.reset)
        read_byte_counter <= 0;

    else if (metadata_fifo_rd_en)
        read_byte_counter <= 0;

    else if (data_fifo_rd_en)
        read_byte_counter <= read_byte_counter + 1'b1;
end

wire data_fifo_empty;
wire metadata_fifo_empty;

// Holds packet bytes
// Latches on rx_byte_valid
data_fifo data_fifo (
    .clk(rmii.clk),
    .srst(rmii.reset),
    .din(rx_byte),
    .wr_en(wr_en),
    .rd_en(data_fifo_rd_en),
    .dout(rx.data),
    .full(), // unused full and empty
    .empty(data_fifo_empty)
);

metadata_fifo rx_metadata_fifo (
    .clk(rmii.clk),
    .srst(rmii.reset),
    .din(rx_byte_counter),
    .wr_en(rx_end && (rx_byte_counter != 0)),
    .rd_en(metadata_fifo_rd_en),
    .dout(rx.frame_length),
    .full(),
    .empty(metadata_fifo_empty)
);

assign rx.frame_available = !metadata_fifo_empty;
assign rx.valid = !data_fifo_empty && rx.frame_available;


endmodule

