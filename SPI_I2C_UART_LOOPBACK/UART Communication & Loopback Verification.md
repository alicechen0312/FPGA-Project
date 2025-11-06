# UART Full-Duplex Communication & Loopback Verification  
**Platform:** Basys 3 (Artix-7 FPGA)  
**Interface:** USB-UART (COM5 @ 115200 bps)  
**Languages:** Verilog HDL + Python  

---

## Project Overview
This project implements and verifies a **UART self-transmit/self-receive (loopback)** system on an FPGA.  
A custom Verilog RTL design (TX and RX modules) communicates with a PC through USB-UART.  
Data is echoed back using a Python script, while **Vivado ILA** and the **7-segment display** provide real-time verification.

---

## What Is UART?

**UART (Universal Asynchronous Receiver/Transmitter)**  
is a widely used serial communication protocol for asynchronous data transfer between devices.

**Key characteristics:**
- **Asynchronous:** No shared clock; both sides use an agreed baud rate.  
- **Frame Format:**
```
[Start Bit][8 Data Bits][Optional Parity][Stop Bit]
```
- **Full-duplex:** TX (Transmit) and RX (Receive) operate independently and simultaneously.  

**Typical connection:**
```
FPGA TX → PC RX
FPGA RX ← PC TX
```


![image](https://hackmd.io/_uploads/BJNBa4sAxe.png)
source: https://www.allaboutcircuits.com/technical-articles/back-to-basics-the-universal-asynchronous-receiver-transmitter-uart/

---

## RTL Design Overview

### Transmitter (uart_tx)
Converts 8-bit parallel data into a serial UART frame for transmission.  

| State | Description |
|--------|--------------|
| `IDLE` | TX line held high, waiting for transmission trigger |
| `START` | Sends a logic-low start bit |
| `DATA` | Shifts out 8 data bits (LSB first) |
| `STOP` | Sends a logic-high stop bit, then returns to IDLE |

```verilog
always @(posedge clk or negedge rstn) begin
  case (state)
    IDLE:  if (tx_start) begin tx_line <= 1'b0; state <= START; end
    START: if (baud_tick) state <= DATA;
    DATA:  if (baud_tick) begin
             tx_line <= tx_data[bit_cnt];
             if (bit_cnt == 7) state <= STOP;
             else bit_cnt <= bit_cnt + 1;
           end
    STOP:  if (baud_tick) begin tx_line <= 1'b1; state <= IDLE; end
  endcase
end
```
### Receiver (uart_rx)

Detects the start bit, samples incoming bits at each baud interval, and reconstructs the original byte.
| State   | Description                         |
| ------- | ----------------------------------- |
| `IDLE`  | Waits for a LOW start bit           |
| `START` | Confirms start bit midpoint         |
| `DATA`  | Samples 8 data bits sequentially    |
| `STOP`  | Checks stop bit, asserts `rx_valid` |

```verilog
always @(posedge clk or negedge rstn) begin
  case (state)
    IDLE:  if (!rx_line) begin state <= START; baud_cnt <= 0; end
    START: if (baud_tick_half) state <= DATA;
    DATA:  if (baud_tick) begin
             rx_shift[bit_cnt] <= rx_line;
             if (bit_cnt == 7) state <= STOP;
             else bit_cnt <= bit_cnt + 1;
           end
    STOP:  if (baud_tick) begin rx_data <= rx_shift; rx_valid <= 1; state <= IDLE; end
  endcase
end

```

## System Block Diagram
```
┌────────────┐       TX        ┌──────────────┐
│   FPGA TX  │ ───────────────▶│  PC (Python) │
│  Verilog   │                 │               │
│            │◀────────────────┤   Echo Back  │
│   FPGA RX  │       RX        └──────────────┘
└────────────┘

```

## Experiment Verification
### 1. ILA Waveform Verification
* Observed signals: `tx_line`, `rx_line`, `baud_tick`, `rx_valid`.
* Results:
    * Start and stop bits aligned with correct timing.
    * Data bits sampled precisely at baud midpoints.
    * No frame or bit errors observed at 115200 bps.
    ![image](https://hackmd.io/_uploads/B1jpsNsCxl.png)


### 2. Seven-Segment Display Feedback
* The received data (`rx_valid = 1`) drives the Basys 3 7-segment display, showing the lower 4 bits of the ASCII code.
* When the Python script echoes data back, the display updates instantly—confirming proper reception.
![8aa1f6b0-dae0-4539-a9db-90fa925d9bff](https://hackmd.io/_uploads/Hyjb2Vj0gg.jpg)


### 3. Python Echo Test
The PC runs a simple `pyserial` script to receive and echo UART data:
```python
import serial, time
ser = serial.Serial("COM5", 115200, timeout=0.01)
print("[Connected to COM5] Waiting for data...\n")

while True:
    if ser.in_waiting:
        data = ser.read(ser.in_waiting)
        print(f"[FPGA→PC] {data}")
        ser.write(data)
        print(f"[PC→FPGA] Echoed back\n")
    time.sleep(0.01)

```
**Example Output:**
```
[FPGA→PC] b'11010111'
[PC→FPGA] Echoed back
```
Result: FPGA TX → PC RX → Python Echo → FPGA RX confirms a stable full-duplex loopback at 115200 bps.
![image](https://hackmd.io/_uploads/SydLnNsAll.png)


## Conclusion
This project successfully implements and verifies a UART self-transmit/self-receive communication system on an FPGA.
It integrates **RTL design, waveform analysis (ILA), hardware feedback, and software interaction**.

**Key achievements:**

* Reliable TX/RX operation at 115200 bps.
* Full-duplex verification via Python echo.
* On-board visual feedback confirming data correctness.

This serves as a reusable reference design for UART communication and FPGA-PC integration.
