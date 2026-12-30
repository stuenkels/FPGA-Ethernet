`timescale 1ns / 1ps
`default_nettype none

// RMII Transmitter
// Sink an ethernet stream
module eth_transmitter (
    eth_RMII.tx         rmii,
    eth_stream.sink     tx

);

// Interframe gap
localparam IFG_BYTES = 12;
localparam PREAMBLE_BYTES = 8; // Includes SFD

// Divide by 2 for MII width
localparam IFG_LENGTH = IFG_BYTES*8/2;
localparam PREAMBLE_LENGTH = PREAMBLE_BYTES*8/2; 

typedef enum logic [1:0] { IDLE, PREAMBLE, DATA, IFG } state;

state pState = IDLE;
state nState;

logic [1:0] tx_data; 
logic tx_valid;

logic [31:0] state_counter;

wire [1:0] dbit_index;
wire [10:0] byte_index;

assign dbit_index = state_counter[1:0];
assign byte_index = state_counter[12:2];

// Handle state transition out of DATA
wire last_byte;
wire last_dbit;

assign last_byte = (byte_index == tx.frame_length - 1'b1);
assign last_dbit = (dbit_index == 2'd3);

// We are ready for the next byte now
assign tx.ready = (pState == DATA) && last_dbit;


always_ff @(posedge rmii.clk) begin
    // Check for reset    
    if (rmii.reset) begin
        state_counter <= 0;
        pState <= IDLE;
    end

    else begin
        pState <= nState;
        // Increment state counter if the next state is the same as the current state
        if (pState != nState)
            state_counter <= 32'b0;
        else
            state_counter <= state_counter + 1'b1;    
    end
end

// Next state logic
always_comb begin
   case (pState) 
    IDLE: begin
        if (tx.frame_available && tx.valid)
            nState = PREAMBLE;
        else
            nState = IDLE;
    end

    PREAMBLE: begin
        if (state_counter == PREAMBLE_LENGTH-1)
            nState = DATA;
        else
            nState = PREAMBLE;
    end

    DATA: begin
        if (last_byte && last_dbit)
            nState = IFG;
        else
            nState = DATA;
    end

    IFG: begin
        if (state_counter == IFG_LENGTH-1) begin
            if (tx.frame_available && tx.valid)
                nState = PREAMBLE;
            else
                nState = IDLE;
        end

       else
            nState = IFG;
    end

    default: nState = IDLE;
   
   endcase 
end

// Output Logic
always_comb begin
   case (pState) 
    IDLE: begin
        tx_valid = 0;
        tx_data  = 0;
    end

    PREAMBLE: begin
        tx_valid = 1'b1;

        if (state_counter == PREAMBLE_LENGTH-1)
            tx_data = 2'b11;
        else
            tx_data  = 2'b01;        
    end

    DATA: begin
        tx_valid = 1'b1;
        // 4 to one multiplexer from the tx.data byte
        tx_data = tx.data[dbit_index * 2 +: 2];
    end

    IFG: begin
        tx_data  = 2'b0;
        tx_valid = 0;
    end

    default: begin
        tx_valid = 0;
        tx_data  = 0;
    end
   
   endcase 
end

// Assign signals on clock
always_ff @(posedge rmii.clk) begin
    if (rmii.reset) begin
        rmii.ETH_TXD  <= 2'b00;
        rmii.ETH_TXEN <= 1'b0;
    end
    else begin
        rmii.ETH_TXD  <= tx_data;
        rmii.ETH_TXEN <= tx_valid;
    end
end

endmodule