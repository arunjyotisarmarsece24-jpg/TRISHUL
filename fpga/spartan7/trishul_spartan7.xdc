## TRISHUL Spartan-7 Constraints Template (e.g., Digilent Arty S7-50, 100 MHz)
create_clock -period 10.000 -name sys_clk [get_ports clk]

## Example pin bindings (uncomment & match your exact Spartan-7 board XDC)
# set_property -dict { PACKAGE_PIN R2 IOSTANDARD SSTL135 } [get_ports clk]
# set_property -dict { PACKAGE_PIN C18 IOSTANDARD LVCMOS33 } [get_ports rst_n]
# set_property -dict { PACKAGE_PIN E18 IOSTANDARD LVCMOS33 } [get_ports soc_halted]
