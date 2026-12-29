`timescale 1ns / 1ps
`default_nettype none

// Read data from wire and package it up
module eth_reciever (
    // RMII Interface
    eth_RMII.rx         rmii,

    // Data signals
    output  logic [7:0] rx_byte,
    output  logic       rx_byte_valid,
    output  logic       rx_start,
    output  logic       rx_end
);

logic [1:0] rx_data;
logic       rx_crsdv;

// Capture data to internal signals
always_ff @(posedge(rmii.clk)) begin
    if (rmii.reset) begin
        rx_data  <= 0;
        rx_crsdv <= 0;
    end

    else begin
        rx_data  <= rmii.ETH_RXD;
        rx_crsdv <= rmii.ETH_CRSDV;
    end
end

// Set up reciever FSM
typedef enum  logic [1:0] { IDLE, PREAMBLE, RECEIVE, ENDFRAME } state;

state pState, nState;

// State transitions
always_ff @(posedge(rmii.clk)) begin
    if (rmii.reset) begin
        pState <= IDLE;
    end

    else
        pState <= nState;
end


// Next State Logic
always_comb begin
    nState = pState;
    case (pState)
        IDLE: begin
            if (rx_crsdv)
                nState = PREAMBLE;
            else
                nState = IDLE;
        end

        PREAMBLE: begin
            if (!rx_crsdv)
                nState = IDLE;
            else if (sfd_detected)
                nState = RECEIVE;
            else
                nState = PREAMBLE;
        end

        RECEIVE: begin
            if (end_of_frame)
                nState = ENDFRAME;
            else
                nState = RECEIVE;
        end

        ENDFRAME: begin
            nState = IDLE;
        end

        default: nState = IDLE;

    endcase
end

logic [7:0] rx_shift;
wire sfd_detected = {rx_data, rx_shift[7:2]} == 8'hD5;
// logic test = {rx_data, rx_shift[7:2]};

// Start of a dbit and the rx-crsdv is 0
wire end_of_frame = dbit_counter[0] && !rx_crsdv;

logic   [1:0]   dbit_counter;
logic   [15:0]  byte_counter; // not used

// Always keep rx_shift updated in its own block
always_ff @(posedge(rmii.clk)) begin
    if (rmii.reset)
        rx_shift <= 0;
    else
        rx_shift <= {rx_data, rx_shift[7:2]};
end

// Manage datapath
always_ff @(posedge(rmii.clk)) begin
    if (rmii.reset) begin
        dbit_counter  <= 0;
        byte_counter  <= 0;
        rx_byte       <= 0;
        rx_byte_valid <= 0;
    end

    else begin
        rx_byte_valid <= 0;
        case (pState)
            IDLE: begin
                dbit_counter  <= 0;
                byte_counter  <= 0;
                rx_byte       <= 0;
                rx_byte_valid <= 0;
            end

            PREAMBLE: begin
                // nothing happens here
            end

            RECEIVE: begin
                if (dbit_counter == 3 && !end_of_frame) begin
                    rx_byte         <= {rx_data, rx_shift[7:2]};
                    rx_byte_valid   <= 1;
                    byte_counter    <= byte_counter + 1;
                end
                // Update dbit
                dbit_counter <= dbit_counter + 1;
            end
        endcase
    end
end


assign rx_start = (pState == PREAMBLE) && (nState == RECEIVE);
assign rx_end   = (pState == ENDFRAME);


endmodule
