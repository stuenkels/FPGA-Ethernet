# Dual Ethernet Pmod
Two [LAN8720A](https://ww1.microchip.com/downloads/en/DeviceDoc/00002165B.pdf) PHYs on a dual Pmod adapter board designed in KiCad. Phy's share a clock and reset, and are configured with management addresses of 0 and 1. Schematic PDF can be found ![here](./Export/Dual-Ethernet-Pmod.pdf). The board has been verified at 100Mbps connection through both ports.

## Assembled PCB
![Ethernet Pmod PCB](./../../Media/Dual-Ethernet-PMOD-PCB.jpg)

## Pinout
Pmod pins are defined by the Pmod standered published by [digilent.com](https://digilent.com/reference/_media/reference/pmod/pmod-interface-specification-1_3_1.pdf). The dual Ethernet Pmod board uses Pmod interface type 1A which has 8 IO logic signals, IO1-8.

### Phy 0 Pmod port

| Pin | Signal   |
|-----|----------|
| IO1 | RST      |
| IO2 | RXD1_0   |
| IO3 | CRS_DV_0 |
| IO4 | TXD0_0   |
| IO5 | CLK      |
| IO6 | RXD0_0   |
| IO7 | TXDEN_0  |
| IO8 | TXD1_0   |

### Phy 1 Pmod port

| Pin | Signal   |
|-----|----------|
| IO1 | RXD1_1   |
| IO2 | RXD0_1   |
| IO3 | TXDEN_1  |
| IO4 | TXD1_1   |
| IO5 | MDIO     |
| IO6 | MDC      |
| IO7 | CRS_DV_1 |
| IO8 | TXD0_1   |

![Pmod Pinout on Schematic](./../../Media/Dual-Ethernet-Pmod-Pinout.png)

## FPGA Constraints
For users of the [Real Digital Blackboard](https://www.realdigital.org/hardware/blackboard) FPGA development board, the following constraints file segment can be used to replace the existing PMOD A and PMOD B segements from the master constraints file.

```
# Two Phy Board Constraints

#PMOD A
set_property -dict { PACKAGE_PIN F16   IOSTANDARD LVCMOS33 } [get_ports { ETH_RXD_1[1] }]; #IO_L6P_T0_35 Sch=JA1_P   
set_property -dict { PACKAGE_PIN F17   IOSTANDARD LVCMOS33 } [get_ports { ETH_RXD_1[0] }]; #IO_L6N_T0_VREF_35 Sch=JA1_N
set_property -dict { PACKAGE_PIN G19   IOSTANDARD LVCMOS33 } [get_ports { ETH_TXEN_1 }]; #IO_L18P_T2_AD13P_35 Sch=JA2_P
set_property -dict { PACKAGE_PIN G20   IOSTANDARD LVCMOS33 } [get_ports { ETH_TXD_1[1] }]; #IO_L18N_T2_AD13N_35 Sch=JA2_N
set_property -dict { PACKAGE_PIN E18   IOSTANDARD LVCMOS33 } [get_ports { ETH_MDIO }]; #IO_L5P_T0_AD9P_35 Sch=JA3_P
set_property -dict { PACKAGE_PIN E19   IOSTANDARD LVCMOS33 } [get_ports { ETH_MDC }]; #IO_L5N_T0_AD9N_35 Sch=JA3_N
set_property -dict { PACKAGE_PIN E17   IOSTANDARD LVCMOS33 } [get_ports { ETH_CRSDV_1 }]; #IO_L3P_T0_DQS_AD1P_35 Sch=JA4_P
set_property -dict { PACKAGE_PIN D18   IOSTANDARD LVCMOS33 } [get_ports { ETH_TXD_1[0] }]; #IO_L3N_T0_DQS_AD1N_35 Sch=JA4_N

                           
#PmodB
set_property -dict { PACKAGE_PIN D19   IOSTANDARD LVCMOS33 } [get_ports { ETH_RSTN }]; #IO_L4P_T0_35 Sch=JB1_P   
set_property -dict { PACKAGE_PIN D20   IOSTANDARD LVCMOS33 } [get_ports { ETH_RXD_0[1] }]; #IO_L4N_T0_35 Sch=JB1_N   
set_property -dict { PACKAGE_PIN F19   IOSTANDARD LVCMOS33 } [get_ports { ETH_CRSDV_0 }]; #IO_L15P_T2_DQS_AD12P_35 Sch=JB2_P
set_property -dict { PACKAGE_PIN F20   IOSTANDARD LVCMOS33 } [get_ports { ETH_TXD_0[0] }]; #IO_L15N_T2_DQS_AD12N_35 Sch=JB2_N
set_property -dict { PACKAGE_PIN C20   IOSTANDARD LVCMOS33 } [get_ports { ETH_REFCLK }]; #IO_L1P_T0_AD0P_35 Sch=JB3_P
set_property -dict { PACKAGE_PIN B20   IOSTANDARD LVCMOS33 } [get_ports { ETH_RXD_0[0] }]; #IO_L1N_T0_AD0N_35 Sch=JB3_N
set_property -dict { PACKAGE_PIN B19   IOSTANDARD LVCMOS33 } [get_ports { ETH_TXEN_0 }]; #IO_L2P_T0_AD8P_35 Sch=JB4_P
set_property -dict { PACKAGE_PIN A20   IOSTANDARD LVCMOS33 } [get_ports { ETH_TXD_0[1] }]; #IO_L2N_T0_AD8N_35 Sch=JB4_N
```