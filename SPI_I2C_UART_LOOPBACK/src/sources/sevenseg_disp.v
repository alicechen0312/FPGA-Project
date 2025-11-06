`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/10/23 15:10:30
// Design Name: 
// Module Name: sevenseg_disp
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


module sevenseg_disp (
    input  wire CLK,
    input  wire RSTN,
    input  wire [7:0] data_in, 
    input wire t_ready, 
    output wire [6:0] SEG,       
    output wire [3:0] AN         
    
);

    reg [3:0] hundreds, tens, ones;
    integer value;
    
    always @(posedge CLK or negedge RSTN) begin
    if (!RSTN) begin
        hundreds <= 0;
        tens     <= 0;
        ones     <= 0;
    end else if (t_ready) begin 
        value    = data_in;
        hundreds <= value / 100;
        tens     <= (value % 100) / 10;
        ones     <= value % 10;
    end
end

    function [6:0] bin_to_seg;
        input [3:0] digit;
        begin
            case (digit)
                4'd0: bin_to_seg = 7'b1000000;
                4'd1: bin_to_seg = 7'b1111001;
                4'd2: bin_to_seg = 7'b0100100;
                4'd3: bin_to_seg = 7'b0110000;
                4'd4: bin_to_seg = 7'b0011001;
                4'd5: bin_to_seg = 7'b0010010;
                4'd6: bin_to_seg = 7'b0000010;
                4'd7: bin_to_seg = 7'b1111000;
                4'd8: bin_to_seg = 7'b0000000;
                4'd9: bin_to_seg = 7'b0010000;
                default: bin_to_seg = 7'b1111111;
            endcase
        end
    endfunction

    reg [15:0] refresh_cnt = 0;
    always @(posedge CLK or negedge RSTN) begin
        if (!RSTN)
            refresh_cnt <= 0;
        else
            refresh_cnt <= refresh_cnt + 1;
    end

    wire [1:0] sel = refresh_cnt[15:14];  

    reg [6:0] seg_r;
    reg [3:0] an_r;

    always @(*) begin
        case (sel)
            2'b00: begin
                seg_r = bin_to_seg(ones);
                an_r  = 4'b1110;
            end
            2'b01: begin
                seg_r = bin_to_seg(tens);
                an_r  = 4'b1101;
            end
            2'b10: begin
                seg_r = bin_to_seg(hundreds);
                an_r  = 4'b1011;
            end
            default: begin
                seg_r = 7'b1111111;
                an_r  = 4'b1111;
            end
        endcase
    end

    assign SEG = seg_r;
    assign AN  = an_r;

endmodule
