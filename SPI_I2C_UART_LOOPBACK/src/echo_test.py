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
