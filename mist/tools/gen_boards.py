#!/usr/bin/env python3
# Genera los proyectos de Quartus de las placas tipo MiST (mist/<placa>/).
# Las asignaciones de pines salen de los proyectos del core NewBrain de Shaeon
# (MiST, SiDi, Calypso, Poseidon) y del MSX_MiST_OSD (SiDi128).
#   uso: gen_boards.py <newbrain> <msx_mist_osd> <salida mist/>
import os, re, sys

nb, msx, out = sys.argv[1:4]

# placa: (carpeta, fuente del .qsf, familia, dispositivo, reloj de entrada,
#         periodo, mult/div de clk_sys, mult/div de clk_vid, macros, Quartus)
BOARDS = {
 'mist':     dict(src=f'{nb}/mist/newbrain_mist.qsf', fam='Cyclone III', dev='EP3C25E144C8',
                  clk='CLOCK_27', per=37.037, sys=(71, 60), vid=(71, 30),
                  macros=['MIST', 'DELTASIGMA_AUDIO', 'BIG_OSD'], q='13.1'),
 'sidi':     dict(src=f'{nb}/sidi/newbrain_sidi.qsf', fam='Cyclone IV E', dev='EP4CE22F17C8',
                  clk='CLOCK_27', per=37.037, sys=(71, 60), vid=(71, 30),
                  macros=['SIDI', 'DELTASIGMA_AUDIO', 'BIG_OSD'], q='17.0'),
 'calypso':  dict(src=f'{nb}/calypso/newbrain_calypso.qsf', fam='Cyclone 10 LP', dev='10CL025YU256C8G',
                  clk='CLK12M', per=83.333, sys=(8, 3), vid=(16, 3),
                  macros=['CALYPSO', 'I2S_AUDIO', 'BIG_OSD'], q='17.0'),
 'poseidon': dict(src=f'{nb}/poseidon/newbrain_poseidon.qsf', fam='Cyclone IV GX', dev='EP4CGX150DF27I7',
                  clk='CLOCK_50', per=20.0, sys=(23, 36), vid=(23, 18),
                  macros=['POSEIDON', 'I2S_AUDIO', 'BIG_OSD'], q='17.0'),
 'sidi128':  dict(src=f'{msx}/extra_sidi128/msx1_SiDi128.qsf', fam='Cyclone 10 LP', dev='10CL120YF484C8G',
                  clk='CLOCK_50', per=20.0, sys=(23, 36), vid=(23, 18),
                  macros=['SIDI128', 'I2S_AUDIO', 'I2S_AUDIO_HDMI', 'DELTASIGMA_AUDIO', 'VGA_8BIT',
                          'USE_HDMI', 'OSB_SERIE', 'BIG_OSD'], q='17.0'),
}

# puertos del top, para quedarse solo con sus asignaciones
PORTS = ['CLOCK_27', 'CLOCK_50', 'CLK12M', 'LED', 'VGA_R', 'VGA_G', 'VGA_B', 'VGA_HS', 'VGA_VS',
         'SPI_SCK', 'SPI_DO', 'SPI_DI', 'SPI_SS2', 'SPI_SS3', 'CONF_DATA0',
         'I2S_BCK', 'I2S_LRCK', 'I2S_DATA', 'AUDIO_L', 'AUDIO_R', 'UART_TX', 'UART_RX',
         'SDRAM_A', 'SDRAM_DQ', 'SDRAM_DQML', 'SDRAM_DQMH', 'SDRAM_nWE', 'SDRAM_nCAS',
         'SDRAM_nRAS', 'SDRAM_nCS', 'SDRAM_BA', 'SDRAM_CLK', 'SDRAM_CKE',
         'HDMI_RST', 'HDMI_R', 'HDMI_G', 'HDMI_B', 'HDMI_HS', 'HDMI_VS', 'HDMI_PCLK', 'HDMI_DE',
         'HDMI_SDA', 'HDMI_SCL', 'HDMI_INT', 'HDMI_MCLK', 'HDMI_BCK', 'HDMI_LRCK', 'HDMI_SDATA']

DROP = re.compile(r'TOP_LEVEL_ENTITY|VERILOG_MACRO|QIP_FILE|SDC_FILE|_FILE |PRE_FLOW_SCRIPT|'
                  r'LAST_QUARTUS_VERSION|ORIGINAL_QUARTUS_VERSION|PROJECT_CREATION_TIME|'
                  r'TIMING_ANALYZER_MULTICORNER_ANALYSIS|NUM_PARALLEL_PROCESSORS|ENABLE_SIGNALTAP|'
                  r'PROJECT_OUTPUT_DIRECTORY|EDA_|VHDL_INPUT_VERSION|VHDL_SHOW_LMF')

def port_of(line):
    m = re.search(r'-to\s+(\S+)', line)
    if not m:
        return None
    return re.sub(r'\[.*', '', m.group(1))

def build_qsf(name, b):
    lines = []
    for l in open(b['src'], encoding='utf-8', errors='replace'):
        l = l.rstrip('\n')
        s = l.strip()
        if not s or s.startswith('#'):
            continue
        if DROP.search(s):
            continue
        p = port_of(s)
        if p is not None and '-section_id' not in s and p not in PORTS:
            continue
        if p in ('LED',) and 'set_location' in s and name == 'mist':
            pass
        lines.append(s)
    head = [
        f'# Osborne 1 para {name} (generado por mist/tools/gen_boards.py)',
        f'set_global_assignment -name ORIGINAL_QUARTUS_VERSION {b["q"]}',
        f'set_global_assignment -name TOP_LEVEL_ENTITY osborne_mist_top',
        f'set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files',
    ]
    head += [f'set_global_assignment -name VERILOG_MACRO "{m}=1"' for m in b['macros']]
    head += [
        'set_global_assignment -name VERILOG_MACRO "NO_DIRECT_UPLOAD=1"',
        '# las ROM (rom/*.hex) se buscan desde la raíz del repositorio',
        'set_global_assignment -name SEARCH_PATH ../..',
        'set_global_assignment -name QIP_FILE ../files.qip',
        'set_global_assignment -name QIP_FILE pll.qip',
        f'set_global_assignment -name SDC_FILE Osborne_{name}.sdc',
        'set_global_assignment -name PRE_FLOW_SCRIPT_FILE "quartus_sh:build_id.tcl"',
    ]
    # sin repetidos, conservando el orden
    seen, body = set(), []
    for l in lines:
        if l not in seen and not any(x in l for x in ('FAMILY ', '-name DEVICE ')):
            seen.add(l); body.append(l)
    body = [f'set_global_assignment -name FAMILY "{b["fam"]}"',
            f'set_global_assignment -name DEVICE {b["dev"]}'] + body
    if not any('GENERATE_RBF_FILE' in l for l in body):
        body.append('set_global_assignment -name GENERATE_RBF_FILE ON')
    return '\n'.join(head + [''] + body) + '\n'

PLL = '''// PLL de la placa {name}: {fin} MHz -> clk_sys {fsys:.3f} MHz (c0) y clk_vid {fvid:.3f} MHz (c1)
`timescale 1 ps / 1 ps
module pll (
	input  wire inclk0,
	output wire c0,
	output wire c1,
	output wire locked
);
	wire [4:0] clk;
	assign c0 = clk[0];
	assign c1 = clk[1];

	altpll altpll_component (
		.inclk({{1'b0, inclk0}}),
		.clk(clk),
		.locked(locked),
		.activeclock(), .areset(1'b0), .clkbad(), .clkena({{6{{1'b1}}}}), .clkloss(),
		.clkswitch(1'b0), .configupdate(1'b0), .enable0(), .enable1(), .extclk(),
		.extclkena({{4{{1'b1}}}}), .fbin(1'b1), .fbmimicbidir(), .fbout(), .fref(), .icdrclk(),
		.pfdena(1'b1), .phasecounterselect({{4{{1'b1}}}}), .phasedone(), .phasestep(1'b1),
		.phaseupdown(1'b1), .pllena(1'b1), .scanaclr(1'b0), .scanclk(1'b0), .scanclkena(1'b1),
		.scandata(1'b0), .scandataout(), .scandone(), .scanread(1'b0), .scanwrite(1'b0),
		.sclkout0(), .sclkout1(), .vcooverrange(), .vcounderrange());
	defparam
		altpll_component.bandwidth_type = "AUTO",
		altpll_component.clk0_divide_by = {sd},
		altpll_component.clk0_duty_cycle = 50,
		altpll_component.clk0_multiply_by = {sm},
		altpll_component.clk0_phase_shift = "0",
		altpll_component.clk1_divide_by = {vd},
		altpll_component.clk1_duty_cycle = 50,
		altpll_component.clk1_multiply_by = {vm},
		altpll_component.clk1_phase_shift = "0",
		altpll_component.compensate_clock = "CLK0",
		altpll_component.inclk0_input_frequency = {ps},
		altpll_component.intended_device_family = "{fam}",
		altpll_component.lpm_type = "altpll",
		altpll_component.operation_mode = "NORMAL",
		altpll_component.pll_type = "AUTO",
		altpll_component.port_activeclock = "PORT_UNUSED",
		altpll_component.port_areset = "PORT_UNUSED",
		altpll_component.port_clkbad0 = "PORT_UNUSED",
		altpll_component.port_clkbad1 = "PORT_UNUSED",
		altpll_component.port_clkloss = "PORT_UNUSED",
		altpll_component.port_clkswitch = "PORT_UNUSED",
		altpll_component.port_configupdate = "PORT_UNUSED",
		altpll_component.port_fbin = "PORT_UNUSED",
		altpll_component.port_inclk0 = "PORT_USED",
		altpll_component.port_inclk1 = "PORT_UNUSED",
		altpll_component.port_locked = "PORT_USED",
		altpll_component.port_pfdena = "PORT_UNUSED",
		altpll_component.port_phasecounterselect = "PORT_UNUSED",
		altpll_component.port_phasedone = "PORT_UNUSED",
		altpll_component.port_phasestep = "PORT_UNUSED",
		altpll_component.port_phaseupdown = "PORT_UNUSED",
		altpll_component.port_pllena = "PORT_UNUSED",
		altpll_component.port_scanaclr = "PORT_UNUSED",
		altpll_component.port_scanclk = "PORT_UNUSED",
		altpll_component.port_scanclkena = "PORT_UNUSED",
		altpll_component.port_scandata = "PORT_UNUSED",
		altpll_component.port_scandataout = "PORT_UNUSED",
		altpll_component.port_scandone = "PORT_UNUSED",
		altpll_component.port_scanread = "PORT_UNUSED",
		altpll_component.port_scanwrite = "PORT_UNUSED",
		altpll_component.port_clk0 = "PORT_USED",
		altpll_component.port_clk1 = "PORT_USED",
		altpll_component.port_clk2 = "PORT_UNUSED",
		altpll_component.port_clk3 = "PORT_UNUSED",
		altpll_component.port_clk4 = "PORT_UNUSED",
		altpll_component.port_clk5 = "PORT_UNUSED",
		altpll_component.port_clkena0 = "PORT_UNUSED",
		altpll_component.port_clkena1 = "PORT_UNUSED",
		altpll_component.port_clkena2 = "PORT_UNUSED",
		altpll_component.port_clkena3 = "PORT_UNUSED",
		altpll_component.port_clkena4 = "PORT_UNUSED",
		altpll_component.port_clkena5 = "PORT_UNUSED",
		altpll_component.port_extclk0 = "PORT_UNUSED",
		altpll_component.port_extclk1 = "PORT_UNUSED",
		altpll_component.port_extclk2 = "PORT_UNUSED",
		altpll_component.port_extclk3 = "PORT_UNUSED",
		altpll_component.self_reset_on_loss_lock = "OFF",
		altpll_component.width_clock = 5;
endmodule
'''

SDC = '''# Osborne 1 para {name}
create_clock -name "{clk}" -period {per} [get_ports {{{clk}}}]
create_clock -name {{SPI_SCK}} -period 41.666 [get_ports {{SPI_SCK}}]

derive_pll_clocks -create_base_clocks
{sdram_clk}
derive_clock_uncertainty

# clk[0] = clk_sys, clk[1] = clk_vid = 2 x clk_sys (mismo PLL, en fase: se
# analizan juntos). La SPI del ARM va aparte.
set_clock_groups -asynchronous -group [get_clocks {{SPI_SCK}}] -group [get_clocks {{pll|altpll_component|auto_generated|pll1|clk[*]{sdram_grp}}}]
{sdram_io}
'''

SDRAM_CLK = ('# Reloj de la SDRAM: clk_sys invertido por un registro DDR del pin (como en el NewBrain)\n'
             'create_generated_clock -name sdram_clk -source [get_pins {pll|altpll_component|auto_generated|pll1|clk[0]}] -invert [get_ports {SDRAM_CLK}]')
SDRAM_IO = '''# SDRAM, igual que en el NewBrain
set_input_delay -clock [get_clocks {sdram_clk}] -max 6.4 [get_ports SDRAM_DQ[*]]
set_input_delay -clock [get_clocks {sdram_clk}] -min 3.2 [get_ports SDRAM_DQ[*]]
set_output_delay -clock [get_clocks {sdram_clk}] -max 1.5 [get_ports {SDRAM_D* SDRAM_A* SDRAM_BA* SDRAM_n* SDRAM_CKE}]
set_output_delay -clock [get_clocks {sdram_clk}] -min -0.8 [get_ports {SDRAM_D* SDRAM_A* SDRAM_BA* SDRAM_n* SDRAM_CKE}]
'''

BUILD_ID = '''# Genera build_id.v con la fecha de compilación
set buildDate [clock format [clock seconds] -format %y%m%d]
set f [open "build_id.v" "w"]
puts $f "`define BUILD_DATE \\"$buildDate\\""
puts $f "`define BUILD_VERSION \\"{name}\\""
close $f
post_message "build_id.v: {name} $buildDate"
'''

for name, b in BOARDS.items():
    d = os.path.join(out, name)
    os.makedirs(d, exist_ok=True)
    rev = f'Osborne_{name}'
    open(os.path.join(d, rev + '.qsf'), 'w').write(build_qsf(name, b))
    open(os.path.join(d, rev + '.qpf'), 'w').write(f'QUARTUS_VERSION = "{b["q"]}"\nPROJECT_REVISION = "{rev}"\n')
    fin = 1e6 / (b['per'] * 1e3) * 1e3 / 1e3
    fin = 1000.0 / b['per']
    sm, sd = b['sys']; vm, vd = b['vid']
    open(os.path.join(d, 'pll.v'), 'w').write(PLL.format(
        name=name, fin=round(fin, 3), fsys=fin * sm / sd, fvid=fin * vm / vd,
        sm=sm, sd=sd, vm=vm, vd=vd, ps=int(round(b['per'] * 1000)), fam=b['fam']))
    open(os.path.join(d, 'pll.qip'), 'w').write(
        'set_global_assignment -name VERILOG_FILE [file join $::quartus(qip_path) "pll.v"]\n')
    sd_ = name in ('mist', 'sidi', 'calypso')
    open(os.path.join(d, rev + '.sdc'), 'w').write(SDC.format(
        name=name, clk=b['clk'], per=b['per'],
        sdram_clk=SDRAM_CLK if sd_ else '', sdram_grp=' sdram_clk' if sd_ else '',
        sdram_io=SDRAM_IO if sd_ else ''))
    open(os.path.join(d, 'build_id.tcl'), 'w').write(BUILD_ID.format(name=name))
    print(name, 'ok')
