`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/10/24 15:30:32
// Design Name: 
// Module Name: I2C_RX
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

module I2C_RX (
    input  wire clk,       // 系統時鐘（例如 100 MHz）
    input  wire rstn,      // 同步低有效 reset
    inout  wire sda,       // I?C SDA 線
    inout  wire scl,       // I?C SCL 線

    output reg  [7:0] data_out, // 接收到的資料
    output reg  valid,          // 一筆資料完成脈波
    output reg  rw_flag         // 0=Master write, 1=Master read
);
     parameter SLAVE_ADDR = 7'h50;
    // ----------------------------------------------------------
    // Open-drain 模型控制
    // ----------------------------------------------------------
    reg sda_oe;          // 1 = 拉低 SDA
    assign sda = sda_oe ? 1'b0 : 1'bz;

    // ----------------------------------------------------------
    // 邊沿偵測與同步化
    // ----------------------------------------------------------
    reg scl_d, sda_d;
    always @(posedge clk) begin
        scl_d <= scl;
        sda_d <= sda;
    end
    wire scl_rise = (scl & ~scl_d);
    wire scl_fall = (~scl & scl_d);

    // START/STOP 偵測
    wire start_cond = (sda_d == 1'b1 && sda == 1'b0 && scl == 1'b1);
    wire stop_cond  = (sda_d == 1'b0 && sda == 1'b1 && scl == 1'b1);

    // ----------------------------------------------------------
    // 狀態機定義
    // ----------------------------------------------------------
    localparam S_IDLE = 0;
    localparam S_ADDR = 1;
    localparam S_ADDR_ACK = 2;
    localparam S_RX_BYTE = 3;
    localparam S_RX_ACK     = 4;
    localparam S_TX_BYTE    = 5;
    localparam S_TX_ACK     = 6;
    
    reg [2:0] state;
    reg [7:0] shifter;
    reg [3:0] bit_cnt;
    reg [6:0] addr_buf;
    reg       addr_match;

    // Slave 內部暫存資料
    reg [7:0] reg_data = 8'hA5; // 若 master 讀取，就傳這個值出去

    // ----------------------------------------------------------
    // 主體狀態機
    // ----------------------------------------------------------
    always @(posedge clk) begin
        if (!rstn) begin
            state      <= S_IDLE;
            bit_cnt    <= 0;
            sda_oe     <= 0;
            data_out   <= 8'h00;
            valid      <= 0;
            rw_flag    <= 0;
            addr_match <= 0;
        end else begin
            valid <= 0;

            // 檢測 START
            if (start_cond) begin
                state   <= S_ADDR;
                bit_cnt <= 4'd7;
                sda_oe  <= 0;
            end
            // 檢測 STOP
            else if (stop_cond) begin
                state   <= S_IDLE;
                sda_oe  <= 0;
            end

            case (state)
                // -----------------------------------------
                // 收 Address + R/W
                // -----------------------------------------
                S_ADDR: begin
                    if (scl_rise) begin
                        shifter <= {shifter[6:0], sda};
                        if (bit_cnt == 0) begin
                            addr_buf   <= shifter[7:1];
                            rw_flag    <= sda;
                            addr_match <= (shifter[7:1] == SLAVE_ADDR);
                            state      <= S_ADDR_ACK;
                        end else
                            bit_cnt <= bit_cnt - 1;
                    end
                end

                // -----------------------------------------
                // 地址 ACK
                // -----------------------------------------
                S_ADDR_ACK: begin
                    if (scl_fall) begin
                        sda_oe <= addr_match ? 1'b1 : 1'b0; // ACK=拉低
                    end
                    if (scl_rise) begin
                        sda_oe <= 0; // 釋放 SDA
                        if (addr_match) begin
                            bit_cnt <= 4'd7;
                            if (rw_flag == 1'b0)
                                state <= S_RX_BYTE;
                            else begin
                                shifter <= reg_data;
                                state <= S_TX_BYTE;
                            end
                        end else
                            state <= S_IDLE;
                    end
                end

                // -----------------------------------------
                // Master → Slave 接收資料
                // -----------------------------------------
                S_RX_BYTE: begin
                    if (scl_rise) begin
                        shifter <= {shifter[6:0], sda};
                        if (bit_cnt == 0)
                            state <= S_RX_ACK;
                        else
                            bit_cnt <= bit_cnt - 1;
                    end
                end

                S_RX_ACK: begin
                    if (scl_fall) begin
                        sda_oe <= 1'b1; // 回 ACK
                    end
                    if (scl_rise) begin
                        sda_oe   <= 0;
                        data_out <= {shifter[6:0], sda};
                        valid    <= 1'b1;
                        state    <= S_IDLE; // 單 byte 實作
                    end
                end

                // -----------------------------------------
                // Slave → Master 傳資料
                // -----------------------------------------
                S_TX_BYTE: begin
                    if (scl_fall) begin
                        sda_oe <= ~shifter[7]; // 傳下一 bit
                        shifter <= {shifter[6:0],1'b0};
                    end
                    if (scl_rise) begin
                        if (bit_cnt == 0)
                            state <= S_TX_ACK;
                        else
                            bit_cnt <= bit_cnt - 1;
                    end
                end

                S_TX_ACK: begin
                    if (scl_rise) begin
                        // Master 在這拍會送 ACK/NACK（SDA=0/1）
                        sda_oe <= 0; // 釋放 SDA
                    end
                    if (scl_fall) begin
                        state <= S_IDLE; // 單 byte
                    end
                end
            endcase
        end
    end

endmodule
