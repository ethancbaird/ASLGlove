import serial
import serial.tools.list_ports
import threading
import queue
import time
import csv
import sys

def read_sensor(ser, sensor_name, data_queue, stop_event):
    """Thread function to continuously read from a single serial port."""
    ser.reset_input_buffer()
    
    while not stop_event.is_set():
        try:
            if ser.in_waiting > 0:
                line = ser.readline().decode('utf-8', errors='replace').strip()
                # Skip startup status lines
                if line and not line.startswith("Error") and not line.startswith("WHO_AM_I"):
                    pc_time = time.perf_counter()
                    data_queue.put((pc_time, sensor_name, line))
        except Exception as e:
            print(f"\nError reading from {sensor_name}: {e}")
            break

def main():
    # Port Scan
    ports = serial.tools.list_ports.comports()
    active_ports = []
    
    print("--- Scanning Serial Ports ---")
    for p in ports:
        if "Bluetooth" not in p.description:
            active_ports.append((p.device, p.description))

    if not active_ports:
        print("No serial devices found. Ensure the device is connected and Arduino Serial Monitor is closed.")
        return

    print(f"Found {len(active_ports)} connected device(s):")
    for i, (device, desc) in enumerate(active_ports):
        print(f"[{i}] {device} - {desc}")

    # Select Port & Naming
    selected_indices = input("\nEnter port number(s) to read (comma-separated, e.g., 0): ")
    try:
        selected_ports = [active_ports[int(i.strip())][0] for i in selected_indices.split(',')]
    except (ValueError, IndexError):
        print("Invalid selection. Exiting.")
        return
    
    sensors = []
    for port in selected_ports:
        name = input(f"Enter sensor location/name for port {port} (e.g., RightLeg_Array): ").strip()
        sensors.append({'port': port, 'name': name or port})

    # Serial Setup
    baud_rate = 115200
    open_ports = []
    for s in sensors:
        try:
            ser = serial.Serial(s['port'], baud_rate, timeout=1)
            open_ports.append((ser, s['name']))
            print(f"Connected to {s['name']} on {s['port']}")
        except serial.SerialException as e:
            print(f"Failed to open {s['port']}: {e}")
            sys.exit(1)

    data_queue = queue.Queue()
    stop_event = threading.Event()
    threads = []

    filename = f"sensor_data_{time.strftime('%Y%m%d_%H%M%S')}.csv"
    
    # Define Column Headers
    headers = [
        "System_Time_s", "Sensor_Name", "MCU_Time_ms", 
        "Accel_X", "Accel_Y", "Accel_Z", 
        "Gyro_X", "Gyro_Y", "Gyro_Z"
    ]
    # Add 12 capacitive stretch channels
    headers.extend([f"Stretch_cm_{i}" for i in range(12)])

    # Data Collection Loop
    with open(filename, 'w', newline='') as csvfile:
        writer = csv.writer(csvfile)
        writer.writerow(headers)

        print(f"\nRecording data to: {filename}")
        print("Press Ctrl+C to stop.\n")

        for ser, name in open_ports:
            t = threading.Thread(target=read_sensor, args=(ser, name, data_queue, stop_event), daemon=True)
            threads.append(t)
            t.start()

        start_time = time.perf_counter()
        samples_collected = 0

        try:
            while True:
                while not data_queue.empty():
                    pc_time, s_name, data_line = data_queue.get()
                    elapsed_pc = pc_time - start_time
                    
                    # Split and strip empty trailing strings
                    sensor_values = [v for v in data_line.split(',') if v != '']
                    
                    # Expecting 19 values (1 MCU_Time + 6 IMU + 12 Capacitive)
                    if len(sensor_values) == 19:
                        row = [f"{elapsed_pc:.6f}", s_name] + sensor_values
                        writer.writerow(row)
                        samples_collected += 1

                current_time = time.perf_counter() - start_time
                sys.stdout.write(f"\rElapsed Time: {current_time:.3f} s | Total Samples: {samples_collected}")
                sys.stdout.flush()
                time.sleep(0.005)

        except KeyboardInterrupt:
            print("\n\nStopping data collection...")
            stop_event.set()

    # Cleanup
    for t in threads:
        t.join()
    for ser, _ in open_ports:
        ser.close()
    
    print(f"\nSuccessfully logged {samples_collected} samples to {filename}.")

if __name__ == '__main__':
    main()