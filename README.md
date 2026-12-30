# FPGA-Based Ethernet Bridge

A two-port Ethernet bridge implemented in SystemVerilog based around a Xilinx Zynq-7000 FPGA and custom Ethernet Pmod PCBs.

![FPGA board with Ethernet working as a bridge](./Media/fpga-hub-working.jpg)

The bridge has been successfully tested with ICMP echo requests and real-world network traffic, including sustained video streaming through YouTube. Speed is verified at 100 Mbps with iPerf3 testing.

## Repository Structure
```
FPGA Ethernet
├── Hardware
│   ├── Dual Ethernet Pmod Board
│   └── Pmod Debugger Board
└── Verilog
    ├── ip
    │   └── Vivado .xci IP configuration files
    ├── src
    │   └── SystemVerilog source files
    └── tests
        └── SystemVerilog testbenches
```

For information on custom hardware, see [Hardware/](./Hardware/README.md)

## Design Objectives

The primary goal of this project was to implement Ethernet frame forwarding using HDL on an FPGA while developing the supporting hardware required to interface with Ethernet networks.

A custom Ethernet Pmod board was designed and built to interface with the two Pmod expansion ports on the [RealDigital Blackboard](https://www.realdigital.org/hardware/blackboard) FPGA board. The Pmod board provides two Ethernet physical layer transceivers (PHYs) connected to the FPGA through the Reduced Media Independent Interface (RMII) protocol. These PHYs are capable of 10/100 Mbps networking.

One of the HDL design objectives was to create a modular system in which new Ethernet ports could easily be added or removed. It also would be simple to create more complex switching logic for a board with three or more Ethernet ports and create a whole Layer 2 switch.

The custom PCBs were designed in KiCad, and the SystemVerilog RTL was synthesized and implemented using AMD Vivado.

## System Architecture

The system is organized into two independent switchport modules, each containing a receiver, transmitter, and FIFO receive buffer.

Incoming Ethernet frames are built from the 2-bit RMII receive bus and stored byte by byte in the receive FIFO. Once a frame has been completely stored, a signal is passed to the opposite switchport's transmitter, and the data is then serialized and written out to the wire.

SystemVerilog interfaces and modports are used to connect the modules, allowing for independent and modular design.

![Design Overview Diagram](./Media/design-overview.png)

## Clock and Timing

This design utilized a two-clock approach. RMII requires a 50 MHz clock signal, and all internal state machines also run at 50 MHz to stay in sync with the Ethernet PHY.

Vivado's Clocking Wizard IP generates two reference clocks from the FPGA board's built-in 100 MHz oscillator. Both are 50 MHz, but one is shifted 180 degrees out of phase. The unshifted clock is used to drive internal state machines and logic, while the shifted clock is fed to the Ethernet PHYs.

The shift provides 10 ns of separation between the rising edges of the clocks, allowing for the signals to be ready for the PHY to read them.

Below is a simulation of the clocks, where `clk_out1` is the clock driving the internal state machines and `clk_out2` is fed to the Ethernet PHYs.

![Clock Testbench Screenshot](./Media/clock-tb.png)

## Implementation Details
### [eth_stream](./Verilog/src/eth_stream.sv) Interface
The `eth_stream` interface defines a stream of Ethernet frame data between modules. Data comes from the source modport and is consumed by the sink modport. Data can be read on assertion of the `valid` signal. The total number of bytes ready to be streamed is set by `frame_length` and can be read from `data`.

First-word fall-through ensures that, on assertion of `valid`, the first byte is already present on `data` and the next byte is read when `ready` is toggled by the sink. A handshake using the logical AND of `valid` and `ready` is performed, making sure both ends of the stream are in a ready state before moving out the next byte.

### [eth_RMII](./Verilog/src/eth_RMII.sv) Interface
The `eth_RMII` interface collects the RMII signals which communicate with the Ethernet PHYs, then defines a modport for transmit (`tx`) and receive (`rx`) signals.

### Switching Fabric
![Switching Fabric Diagram](./Media/switching-fabric-diagram.png)

The current switching fabric is defined in [top.sv](./Verilog/src/top.sv) and simply connects each switchport's `eth_stream` sink and source interfaces together. This means any data received on one switchport is transmitted out of the other switchport.

The modular design makes the addition of more complex switching logic simple. A switch fabric module can be inserted which could perform MAC-based switching decisions.

### [Receiver](./Verilog/src/eth_reciever.sv)
The Ethernet receiver module connects to a PHY over the `eth_RMII` `rx` modport. It contains a state machine which reconstructs bytes from the 2-bit RMII receive interface and sends them to the switchport through four signals: `rx_byte`, `rx_byte_valid`, `rx_start`, and `rx_end`.

The switchport begins listening on the assertion of `rx_start` and stores the byte on assertion of `rx_byte_valid`. This signal is asserted after the preamble and start-of-frame delimiter are received. Because RMII exposes a 2-bit RX bus, bytes are read from the PHY 2 bits at a time on each clock pulse. This means a byte will be valid every 4 clock cycles. When `rx_end` is asserted, the upstream switchport will stop recording incoming bytes and denote the length of the frame in a metadata buffer.

The receiver's internal state machine is documented in the following diagram.

![Ethernet Receiver FSM](./Media/eth-reciever-fsm.png)

### [Transmitter](./Verilog/src/eth_transmitter.sv)
The Ethernet transmitter module, like the receiver, connects to a PHY over the `eth_RMII` interface, using the `tx` modport. It also acts as an `eth_stream` sink, taking a stream of bytes and transmitting them over the wire.

Because the receiver only stores frame data in the receive FIFO buffer, the preamble and start-of-frame delimiter (SFD) byte must be dynamically generated. Future revisions may implement frame check sequence (FCS) validation in the receiver to detect and discard corrupted Ethernet frames.

The internal state machine starts in an IDLE state, waiting for the `eth_stream` `valid` signal to go high. When `valid` is asserted, the transmitter begins sending the preamble and SFD. Then data is transmitted for each byte in the `eth_stream` buffer, defined by the `frame_length` signal. After the frame is sent, a mandatory waiting period called the interframe gap (IFG) takes place.

A shared state counter (`state_counter`) tracks the number of clock cycles spent in the current state. The counter increments on each clock cycle and resets whenever the state machine transitions to a different state. This allows a single counter to control preamble generation, frame serialization, and interframe gap timing.

Below is a diagram of the transmitter's state machine.
![Ethernet Transmitter FSM Diagram](./Media/eth-transmitter-fsm.png)

### [Switchport](./Verilog/src/eth_switchport.sv)
The switchport module contains an Ethernet transmitter and receiver and requires an `eth_RMII` interface which it connects to the two submodules. It also has an `eth_stream` connection, where it populates the source modport and connects the sink modport to the transmitter.

The main job of the switchport is populating the `eth_stream` source modport. The switchport contains the receive FIFO buffer and a metadata FIFO buffer. The receive FIFO, or data FIFO, is 8 bits wide and holds bytes of an incoming frame.

Because frames are dynamic in length, an 11-bit-wide metadata FIFO holds one entry for each frame received. The metadata is the length in bytes of an incoming frame, populated after the entire frame has been received. The split FIFO design allows for a frame to be stored without over-allocation of internal BRAM.

When the metadata buffer is not empty, the switchport will update the `eth_stream` to inform the sink module that a frame is ready to read.

## Testing Methodology
SystemVerilog testbenches were used to validate the receiver in [Verilog/tests/](./Verilog/tests/). Implementation testing was then performed on the FPGA using logic analyzers to probe transmitted signals. The [Pmod Debugger](./Hardware/PMOD%20Debugger/) breakout made it easy to connect a logic analyzer between the Pmod modules and the FPGA board.

The signals captured by the logic analyzer were processed by a signal decoder, decoded bytes are displayed at the top of the screen. The transmitter first sends the preamble, an alternating series of 0s and 1s or 0x55 in hexadecimal. It then sends 0xD5 which is the start-of-frame delimiter before moving into the general packet data.

![Logic Analyzer Transmit Screenshot](./Media/logic-analyzer-transmit.png)

Below is a screenshot of [eth_reciever_tb](./Verilog/tests/eth_reciever_tb.sv), demonstrating the ability of the receiver to successfully package the 2-bit-wide RMII RX signals into full bytes. Notice how the `rx_start` signal is not asserted until after the preamble has been received.

![Receive Simulation](./Media/recieve-simulation.png)

## Verification

The design was verified by running ICMP pings through the bridge, connecting a host on one side to a host on the other. Wireshark was utilized to verify data transmission and for basic debugging.

```
Pinging 10.99.0.1 with 32 bytes of data:
Reply from 10.99.0.1: bytes=32 time<1ms TTL=255
Reply from 10.99.0.1: bytes=32 time=1ms TTL=255
Reply from 10.99.0.1: bytes=32 time=1ms TTL=255
Reply from 10.99.0.1: bytes=32 time=1ms TTL=255

Ping statistics for 10.99.0.1:
    Packets: Sent = 4, Received = 4, Lost = 0 (0% loss),
Approximate round trip times in milli-seconds:
    Minimum = 0ms, Maximum = 1ms, Average = 0ms
```

Throughput was verified using the iPerf3 speed test tool. A sustained test was performed over 850 seconds and the results can be viewed in the [iPerf results](./Media/iperf3-results.txt) file.

```
> .\iperf3.exe -c 10.99.0.1
Connecting to host 10.99.0.1, port 5201
[  4] local 10.99.0.100 port 10923 connected to 10.99.0.1 port 5201
[ ID] Interval           Transfer     Bitrate
[  4]   0.00-1.01   sec  12.4 MBytes   103 Mbits/sec
[  4]   1.01-2.01   sec  11.2 MBytes  94.9 Mbits/sec
[  4]   2.01-3.00   sec  11.2 MBytes  94.6 Mbits/sec
[  4]   3.00-4.00   sec  11.2 MBytes  94.7 Mbits/sec
[  4]   4.00-5.01   sec  11.5 MBytes  95.4 Mbits/sec
[  4]   5.01-6.01   sec  11.4 MBytes  95.4 Mbits/sec
[  4]   6.01-7.01   sec  11.2 MBytes  94.7 Mbits/sec
[  4]   7.01-8.01   sec  11.2 MBytes  94.4 Mbits/sec
[  4]   8.01-9.01   sec  11.4 MBytes  95.6 Mbits/sec
[  4]   9.01-10.00  sec  11.2 MBytes  94.6 Mbits/sec
- - - - - - - - - - - - - - - - - - - - - - - - -
[ ID] Interval           Transfer     Bitrate
[  4]   0.00-10.00  sec   114 MBytes  95.7 Mbits/sec                  sender
[  4]   0.00-10.13  sec   114 MBytes  94.5 Mbits/sec                  receiver

iperf Done.
```

## Implemented Design Information

The two-port Ethernet bridge was implemented on a Xilinx Zynq-7000 XC7Z007S using AMD Vivado. The complete design utilizes fewer than 300 LUTs and 6% of the available block RAM, with each switchport containing a 4 KiB receive data FIFO.

### Post-Implementation Resource Usage
| Resource       | Utilization | Utilization % |
|----------------|-------------|---------------|
| LUT            | 299         | 2.08          |
| FF             | 424         | 1.47          |
| BRAM           | 3           | 6.00          |
| MMCM           | 1           | 50.00         |


### Post-Implementation Timing Summary
The design operates on a 50 MHz clock. All analyzed setup and hold timing requirements were satisfied.
| Metric               |  Result (ns) |
|----------------------|--------------|
| Worst Negative Slack | 12.356       |
| Total Negative Slack | 0.000        |
| Worst Hold Slack     | 0.031        |
| Total Hold Slack     | 0.000        |

## Future Plans and Design Goals

### PHY Management
The current iteration of the FPGA design does not take into account the state of the Ethernet PHYs, assuming they are up and attempting to send packets whenever packets are available to send. The dual Ethernet Pmod adapter exposes the PHYs' Serial Management Interface (SMI) over the Pmod connection. SMI allows the controlling device to read and write to status registers, containing information such as link status, auto-negotiation, and other management functions. 

A future design could use this interface to check the PHYs' status before transmission or to configure it into a custom state.

### 10 Mbps Link Support
The support of 10 Mbps networking would require an update to the receive and transmit state machines. If the PHY negotiates a 10 Mbps link, the FPGA could read that information from SMI and adjust the transceiving logic accordingly.

### Layer 2 Switching
As mentioned before, a future goal is to implement full Layer 2 switching capabilities. MAC-based forwarding decisions are the first part in this, and potentially other switch features such as VLANs and support of protocols like spanning tree.

### ARM Processor Integration
The Xilinx Zynq-7000 SoC contains an Arm Cortex-A9 processor, which has an internal link into the FPGA. This means custom hardware can easily be interfaced with software written for the ARM core. An operating system could be written, similar to a Cisco IOS, which runs protocols and allows for management of the switching hardware.

### Custom FPGA Hardware
A custom FPGA board is something also being considered, such as an FPGA development board with multiple built-in Ethernet PHYs. This would allow for more complex experiments in hardware-accelerated switching.

## References
- **[eth_counter — FPGAs for Beginners](https://github.com/HDLForBeginners/Examples/tree/main/eth_counter)**  
  Stacy's RMII Ethernet transmitter implementation provided a reference
  for the transmitter state machine developed in this project,
  particularly the use of a shared state counter to control state
  transitions and transmission timing.

- **[Ethernet Pmod — Brian Swetland](https://github.com/swetland/ethernet-pmod)**  
  Brian Swetland's Ethernet Pmod served as a hardware design reference
  during development of the Dual Ethernet Pmod. An earlier prototype
  was developed from a fork of this design, incorporating a lower-cost
  Ethernet connector, and was used for initial FPGA interface testing.

- **[LAN8720A/LAN8720Ai Datasheet — Microchip Technology](https://ww1.microchip.com/downloads/aemDocuments/documents/UNG/ProductDocuments/DataSheets/LAN8720A-LAN8720Ai-Data-Sheet-DS00002165.pdf)**  
  Primary technical reference for Ethernet PHY integration, RMII timing
  requirements, hardware configuration, and schematic design.
