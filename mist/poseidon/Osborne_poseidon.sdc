# Osborne 1 para poseidon
create_clock -name "CLOCK_50" -period 20.0 [get_ports {CLOCK_50}]
create_clock -name {SPI_SCK} -period 41.666 [get_ports {SPI_SCK}]

derive_pll_clocks -create_base_clocks

derive_clock_uncertainty

# clk[0] = clk_sys, clk[1] = clk_vid = 2 x clk_sys (mismo PLL, en fase: se
# analizan juntos). La SPI del ARM va aparte.
set_clock_groups -asynchronous -group [get_clocks {SPI_SCK}] -group [get_clocks {pll|altpll_component|auto_generated|pll1|clk[*]}]

