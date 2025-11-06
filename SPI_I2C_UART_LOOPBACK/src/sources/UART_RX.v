`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/10/23 00:51:41
// Design Name: 
// Module Name: UART_RX
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module UART_RX (
    input  wire CLK,
    input  wire RSTN,
    input  wire RX_LINE,
    output reg  [7:0] RX_DATA,
    output reg        RX_VALID
);
    parameter CLK_FREQ = 50_000_000;
    parameter BAUDRATE = 115200;
    localparam DIVISOR  = CLK_FREQ / BAUDRATE;
    localparam HALF_DIV = DIVISOR / 2;

    localparam [2:0] IDLE  = 0,
                     START = 1,
                     DATA  = 2,
                     STOP  = 3;

    reg [2:0]  state;
    reg [3:0]  bit_cnt;
    reg [15:0] sample_cnt;
    reg [7:0]  shift_reg;

    always @(posedge CLK or posedge RSTN) begin
        if (~RSTN) begin
            state <= IDLE;
            bit_cnt <= 0;
            sample_cnt <= 0;
            RX_VALID <= 0;
            RX_DATA <= 0;
            shift_reg <= 0;
        end else begin
            RX_VALID <= 0;

            case (state)
                IDLE: begin
                    if (RX_LINE == 1'b0) begin
                        state <= START;
                        sample_cnt <= 0;
                    end
                end

                START: begin
                    if (sample_cnt == HALF_DIV) begin
                        if (RX_LINE == 1'b0) begin
                            state <= DATA;
                            bit_cnt <= 0;
                            sample_cnt <= 0;
                        end else begin
                            state <= IDLE; 
                        end
                    end else
                        sample_cnt <= sample_cnt + 1;
                end

                DATA: begin
                    if (sample_cnt == DIVISOR - 1) begin
                        sample_cnt <= 0;
                        shift_reg[bit_cnt] <= RX_LINE;
                        if (bit_cnt == 7)
                            state <= STOP;
                        bit_cnt <= bit_cnt + 1;
                    end else
                        sample_cnt <= sample_cnt + 1;
                end

                STOP: begin
                    if (sample_cnt == DIVISOR - 1) begin
                        if (RX_LINE == 1'b1) begin
                            RX_DATA <= shift_reg;
                            RX_VALID <= 1'b1;
                        end
                        state <= IDLE;
                        sample_cnt <= 0;
                    end else
                        sample_cnt <= sample_cnt + 1;
                end
            endcase
        end
    end
endmodule
