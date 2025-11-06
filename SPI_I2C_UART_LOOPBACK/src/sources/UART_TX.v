`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/10/23 00:51:41
// Design Name: 
// Module Name: UART_TX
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


 module UART_TX (
    input  wire       CLK,
    input  wire       RSTN,
    input  wire [7:0] TX_DATA,
    input  wire       TX_START,
    output reg        TX_LINE,   
    output reg        TX_BUSY
);
    parameter CLK_FREQ = 100_000_000;
    parameter BAUDRATE = 115200;
    localparam DIVISOR = CLK_FREQ / BAUDRATE;

    reg [15:0] baud_cnt;
    reg [3:0] bit_cnt;
    reg [9:0] shift_reg;

   always @(posedge CLK or posedge RSTN) begin
        if (~RSTN) begin
            baud_cnt <= 0;
            TX_LINE <= 1'b1;
            TX_BUSY <= 1'b0;
            bit_cnt <= 0;
            shift_reg <= 10'b1111111111;
        end else if (baud_cnt == DIVISOR - 1) begin
            baud_cnt <= 0;
            if (TX_BUSY) begin
                TX_LINE <= shift_reg[0];
                shift_reg <= {1'b1, shift_reg[9:1]};
                if (bit_cnt == 9) begin
                    TX_BUSY <= 0;
                    bit_cnt <= 0;
                end else
                    bit_cnt <= bit_cnt + 1;
            end else if (TX_START) begin
                shift_reg <= {1'b1, TX_DATA, 1'b0}; 
                TX_BUSY <= 1'b1;
                bit_cnt <= 0;
            end
        end else begin
            baud_cnt <= baud_cnt + 1;
        end
    end

   
endmodule
