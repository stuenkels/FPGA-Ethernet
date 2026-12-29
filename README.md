# FPGA-Based Ethernet Bridge

A two port Ethernet Bridge implmented in SystemVerilog based around a Xilinx Zynq-7000 FPGA and custom Ethernet PMOD PCBs.

![FPGA board with Ethernet working as a hub](./Media/fpga-hub-working.jpg)

ICMP Ping results from transmitting data through the FPGA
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

## Repository Structure
```
FPGA Ethernet
├── Hardware
│   ├── Dual Ethernet Pmod Board
│   └── Pmod Debugger Board  
└── Verilog
    ├── ip
    │   └── Vivado .xci IP configration files
    ├── src
    │   └── SystemVerilog source files
    └── tests
        └── SystemVerilog testbenches
```

## Design Objectives

The primary goal of this project was to implment Ethernet frame fowarding in HDL into an FPGA while developing the suporting hardware required to interface with Ethernet networks. 

A custom Ethernet PMOD board was designed and built to interface with the two PMOD expansion ports on the [RealDigital Blackboard](https://www.realdigital.org/hardware/blackboard) FPGA board. The PMOD board provides two Ethernet Physical Interfaces (Ethernet Phys) conncted to the FPGA through the Reduced Media Independent Interface (RMII) protocol. These Phys are capable of 10/100Mbps networking.

One of the HDL design objects was to create a modular system in which new Ethernet ports could easily be added or removed. It also would be simple to create more complex switching logic for a board with three or more ethernet ports, and create a whole layer-2 switch.

The custom PCBs were designed in KiCad, and the SystemVerilog RTL was synthesized and implemented using AMD Vivado.

## System Architecture

The system is organized into two independent switchport modules, each containing a reciever, transmitter, and FIFO recieve buffer.

Incomming Ethernet frames are built from the 2-bit RMII recieve bus and stored byte by byte into the recieve transmitter. Once a frame has been compleatly stored, a signal is passed to the opposite switchport's transmitter and the data is then searalized and written out to the wire.

SystemVerilog interfaces and modports are used to connect the modules, allowing for independent and modular design.

![Design Overview Diagram](./Media/design-overview.png)

## Clock and Timing

This designed utalized a two clock approach. RMII requires a 50MHz clock signal, and all internal state machines also run at 50MHz to stay in sync with the ethernet phy. 

Using Vivado's clock wizard IP, two reference clocks are generated from the FPGA boards built in 100MHz oscilator. Both are 50MHz, but one is shifted 180 degrees out of phase. The unshifted clock is used to drive internal state machines and logic, while the shifted clock is fed to the Ethernet Phys.

The shift provides 10ns of seperation between the clock rising edges, allowing for the signals to be ready for the phy to read them.

Below is a simulation of the clocks, where `clk_out1` is the clock driving the internal state machines and `clk_out2` is fed to the Ethernet Phys.

![Clock Test Bench Screen Shot](./Media/clock-tb.png)

## Implimintation Details
### [eth_stream](./Verilog/src/eth_stream.sv) Interface
The eth_stream interface defines a stream of Ethernet frame data between modules. Data comes from the source modport and is consumed by the sink modport. Data can be read on assertion of the `valid` signal. The total number of bytes ready to be streamed is set by `frame_length`, and can be read from `data`. 

First word fall through ensures that on assertion of `valid` the first byte is already present on `data` and the next byte is read when `ready` is toggled by the sink. A handshake using the logical anding of `valid` and `ready` is performed, making sure both ends of the stream are in a ready state before moving out the next byte.

### [eth_RMII](./Verilog/src/eth_RMII.sv) Interface
The eth_RMII interface collects the RMII signals which communicate with the Ethernet PHYs, then defines a modport for transmit (tx) and recieve (rx) signals.

### Switching Fabric
![Switching Fabric Diagram](./Media/switching-fabric-diagram.png)
The current switching fabric is defined in [top.v](./Verilog/src/top.sv) and simply connects each switchports eth_stream sink and source interfaces together. This means any data recieved on one switchport is immediately transmitted out of the other switchport. 

The modular design makes the addition of more complex switching logic simple. A switch fabric module can be inserted which could perform MAC based switching decisions.

### [Reciever](./Verilog/src/eth_reciever.sv)
The Ethernet reciever module connects to a Phy over the `eth_RMII` rx modport. It contains a state machine which reconstructs bytes from the 2-bit RMII recieve interface and sends them to the switchport through four signals, `rx_byte`, `rx_byte_valid`, `rx_start`, and `rx_end`. 

The switchport begins listening on the assertion of `rx_start` and stores the byte on assertion of `rx_byte_valid`. This signal is asserted after the preamble and start of frame delimiter is recieved. Because RMII exposes a 2-bit RX bus, bytes are read from the Phy 2 bits at a time on each clock pulse. This means a byte will be valid every 4 clock cycles. When `rx_end` is asserted, the upstream switchport will stop recording incoming bytes and denote the length of the frame in a buffer. 

The reciever's internal state machine is doccumented in the following diagram.

![Eth Reciever FSM](./Media/eth-reciever-fsm.png)

### [Transmitter](./Verilog/src/eth_transmitter.sv)
The Ethernet transmitter module, like the reciever, connects to a Phy over the `eth_RMII` interface, using the tx modport. It also acts as an `eth_stream` sink, taking a stream of bytes and transmitting them over the wire.

Because the reciever only stores frame data in the recieve FIFO buffer, the preamble and start of frame delimeter (SFD) byte must be dynamically generated.Future revisions may implement frame check sequence (FCS) validation in the receiver to detect and discard corrupted Ethernet frames.

The internal state machine starts in an IDLE state, waiting for the `eth_stream` `valid` signal to go high. When `valid` is asserted the transmitter begins sending the preamble and SFD. Then data is transmitted for each byte in the `eth_stream` buffer, defined by `frame_length` signal. After the frame is sent, a mandatory waiting period takes places called the interframe gap (IFG).

A shared state counter (state_counter) tracks the number of clock cycles spent in the current state. The counter increments on each clock cycle and resets whenever the state machine transitions to a different state. This allows a single counter to control preamble generation, frame serialization, and interframe gap timing.

Below is a diagram of the transmitters state machine.
![Ethernet Transmitter FSM Diagram](./Media/eth-transmitter-fsm.png)

### [Switchport](./Verilog/src/eth_switchport.sv)
The switchport module contains an Ethernet transmitter and reciever, and requires an `eth_RMII` stream which it connects to the two submodules. It also has a `eth_stream` connection, where it populates the source modport and connects the sink modport to the transmitter.

The main job of the switchport is populating the `eth_stream` source modport. The switchport contains the recieve FIFO buffer and a metadata FIFO buffer. The recieve FIFO, or data FIFO, is 8 bits wide and holds bytes of an incomming frame. 

Because frames are dynamic in length, a 11-bit wide metadata FIFO holds one entry for each frame recieved. The metadata is the length in bytes of an incomming frame, populated after the entire frame has been recieved. The split FIFO design allows for a frame to be stored without over-allocation of internal BRAM.

When the metadata buffer is not empty, the switchport will update the `eth_stream` to inform the sink module that a frame is ready to read.

## Testing methodology
SystemVerilog testbenches exist in [Verilog\tests\\](./Verilog/tests/), however most testing was performed on the FPGA using logic analyzers to probe transmitted signals. Using the [Pmod Debugger](./Hardware/PMOD%20Debugger/) breakout, a logic analzyer could easily be connected between the PMOD modules and the FPGA board.

Below is a screen shot of the [eth_reciever_tb](./Verilog/tests/eth_reciever_tb.sv), demonstrainting the ability for the reciever to succesfually package the two bit wide RMII rx signals into full bytes. Notice how the `rx_start` signal is not asserted until after the preamble has been received. 

![Recieve Simulation](./Media/recieve-simulation.png)


## References
- The [eth_counter](https://github.com/HDLForBeginners/Examples/tree/main/eth_counter) example project written by Stacy from <em>FPGAs for Beginners</em> contains an RMII transmitter state machine which this design took inspriation from, notibaly the state_counter mechanism for deciding state transitions.
-  Brian Swetland's [Ethernet Pmod](https://github.com/swetland/ethernet-pmod) design helped with the development of the Dual Ethernet Pmod adapter. I also created a fork of his project to use a cheaper ethernet connector and used that board with early tests.
- The [LAN8720A](https://ww1.microchip.com/downloads/aemDocuments/documents/UNG/ProductDocuments/DataSheets/LAN8720A-LAN8720Ai-Data-Sheet-DS00002165.pdf) Ethernet Physical Interface datasheet which contains RMII timing diagrams and hardware design details.