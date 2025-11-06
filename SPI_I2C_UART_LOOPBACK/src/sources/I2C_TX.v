`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/10/24 15:30:32
// Design Name: 
// Module Name: I2C_TX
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


module I2C_TX(
    

    input  wire clk,
    input  wire rstn,
    
    // 匯流排
    inout  wire sda,
    inout  wire scl,
    
    // 控制
    input  wire start,          // 啟動一次傳輸
    input  wire rw,             // 0=write, 1=read
    input  wire [6:0] slave_addr,
    input  wire [7:0] data_in,  // 要送的資料
    output reg  [7:0] data_out, // 收回的資料
    output reg  busy,
    output reg  done,
    output reg  ack_error
);
    parameter SYS_CLK_HZ = 100_000_000;
    parameter I2C_CLK_HZ = 100_000;

    //----------------------------------------------------------
    // I?C clock divider
    //----------------------------------------------------------
    localparam DIV = SYS_CLK_HZ / (I2C_CLK_HZ * 4);
    reg [$clog2(DIV)-1:0] div_cnt;
    reg [1:0] phase;  // 0~3
    reg bit_tick;

    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            div_cnt  <= 0;
            phase    <= 0;
            bit_tick <= 0;
        end else begin
            if (div_cnt == DIV-1) begin
                div_cnt  <= 0;
                phase    <= phase + 1'b1;
                bit_tick <= 1;
            end else begin
                div_cnt  <= div_cnt + 1;
                bit_tick <= 0;
            end
        end
    end

    //----------------------------------------------------------
    // Open-drain 模擬
    //----------------------------------------------------------
    reg scl_oe, sda_oe;  // 1 = 拉低
    assign scl = (scl_oe) ? 1'b0 : 1'bz;
    assign sda = (sda_oe) ? 1'b0 : 1'bz;

    //----------------------------------------------------------
    // FSM
    //----------------------------------------------------------
    
    localparam IDLE = 0;
    localparam START_A = 1;
    localparam START_B = 2;
    localparam SEND_ADDR = 3;
    localparam ADDR_ACK = 4;
    localparam WRITE_BYTE = 5;
    localparam WRITE_ACK = 6;
    localparam READ_BYTE = 7;
    localparam READ_ACK = 8;
    localparam STOP_A = 9;
    localparam STOP_B = 10;
    localparam DONE = 11;
    

    reg [3:0] st;
    reg [3:0] bit_cnt;
    reg [7:0] shifter;
    reg sda_sampled;

    wire scl_rise = (bit_tick && phase==0);
    wire scl_fall = (bit_tick && phase==2);

    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            st        <= IDLE;
            busy      <= 0;
            done      <= 0;
            ack_error <= 0;
            scl_oe    <= 0;
            sda_oe    <= 0;
            bit_cnt   <= 0;
            data_out  <= 8'h00;
        end else begin
            if (scl_rise) sda_sampled <= sda;  // 讀取 SDA
            
            done <= 0;
            case (st)
                IDLE: begin
                    scl_oe <= 0; sda_oe <= 0;
                    busy   <= 0;
                    if (start) begin
                        busy <= 1;
                        st   <= START_A;
                    end
                end

                START_A: begin
                    // 在 SCL 高時拉低 SDA => START
                    sda_oe <= 1;
                    if (scl_fall) begin
                        // 裝載位址+R/W
                        shifter <= {slave_addr, rw};
                        bit_cnt <= 7;
                        st      <= START_B;
                    end
                end

                START_B: begin
                    sda_oe <= ~shifter[7];  // MSB first
                    if (scl_fall) st <= SEND_ADDR;
                end

                SEND_ADDR: begin
                    if (scl_rise) begin
                        if (bit_cnt == 0) begin
                            sda_oe <= 0;  // 釋放準備收ACK
                            st <= ADDR_ACK;
                        end else begin
                            shifter <= {shifter[6:0],1'b0};
                            bit_cnt <= bit_cnt - 1;
                        end
                    end else if (scl_fall && bit_cnt != 0) begin
                        sda_oe <= ~shifter[7];
                    end
                end

                ADDR_ACK: begin
                    if (scl_rise) begin
                        if (sda_sampled) ack_error <= 1;  // 應為0
                    end
                    if (scl_fall) begin
                        if (rw==0)
                            st <= WRITE_BYTE;
                        else begin
                            bit_cnt <= 7;
                            shifter <= 8'h00;
                            st <= READ_BYTE;
                        end
                    end
                end

                WRITE_BYTE: begin
                    shifter <= data_in;
                    sda_oe  <= ~data_in[7];
                    bit_cnt <= 7;
                    st <= WRITE_ACK;
                end

                WRITE_ACK: begin
                    if (scl_rise) begin
                        if (bit_cnt == 0) begin
                            sda_oe <= 0;
                            st <= STOP_A;
                        end else begin
                            shifter <= {shifter[6:0],1'b0};
                            bit_cnt <= bit_cnt - 1;
                            sda_oe  <= ~shifter[6];
                        end
                    end
                end

                READ_BYTE: begin
                    sda_oe <= 0;  // 釋放讓對方驅動
                    if (scl_rise) begin
                        shifter <= {shifter[6:0], sda};
                        if (bit_cnt == 0) begin
                            data_out <= {shifter[6:0], sda};
                            st <= READ_ACK;
                        end else bit_cnt <= bit_cnt - 1;
                    end
                end

                READ_ACK: begin
                    sda_oe <= 0; // NACK（只讀1 byte）
                    if (scl_fall) st <= STOP_A;
                end

                STOP_A: begin
                    // SDA 低，SCL 拉高後 SDA 拉高 => STOP
                    sda_oe <= 1;
                    if (scl_rise) st <= STOP_B;
                end

                STOP_B: begin
                    sda_oe <= 0; // 釋放 => SDA上升
                    if (scl_fall) st <= DONE;
                end

                DONE: begin
                    busy <= 0;
                    done <= 1;
                    st   <= IDLE;
                end
            endcase
        end
    end
endmodule

