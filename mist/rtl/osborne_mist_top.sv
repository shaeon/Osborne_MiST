//============================================================================
// Osborne 1: top común a las placas tipo MiST
//
//   MiST      (Cyclone III EP3C25)       mist/mist/      macro MIST
//   SiDi      (Cyclone IV E EP4CE22)     mist/sidi/      macro SIDI
//   SiDi128   (Cyclone 10 LP 10CL120)    mist/sidi128/   macro SIDI128
//   Calypso   (Cyclone 10 LP 10CL025)    mist/calypso/   macro CALYPSO
//   Poseidon  (Cyclone IV GX EP4CGX150)  mist/poseidon/  macro POSEIDON
//
// La máquina (rtl/osborne1.sv) es la misma que en MiSTer. Lo que cambia con
// la placa es el reloj de entrada, los bits de VGA, el audio, los LEDs y
// dónde va la RAM principal de 64 KB:
//
//   - MiST, SiDi y Calypso tienen 66 bloques M9K (~600 Kbit) y la máquina
//     entera en block RAM pide unos 610 Kbit, sin contar el OSD ni el
//     scandoubler. Ahí la RAM va a la SDRAM (EXT_RAM = 1) y el vídeo lee de
//     una copia de F000-FFFF en block RAM.
//   - Poseidon y SiDi128 tienen block RAM de sobra (EP4CGX150 y 10CL120) y la
//     RAM se queda dentro, igual que en MiSTer.
//
// Estructura tomada del core NewBrain (rtl/newbrain_top.sv) de Shaeon.
//============================================================================
`default_nettype none

`ifdef MIST
`define UN_SOLO_LED
`define RELOJ_27
`define RAM_SDRAM
`endif
`ifdef SIDI
`define UN_SOLO_LED
`define RELOJ_27
`define RAM_SDRAM
`endif
`ifdef CALYPSO
`define RELOJ_12
`define RAM_SDRAM
`endif
`ifdef POSEIDON
`define UN_SOLO_LED
`define RELOJ_50
`endif
`ifdef SIDI128
`define UN_SOLO_LED
`define RELOJ_50
`endif

module osborne_mist_top(
`ifdef RELOJ_27
	input         CLOCK_27,
`elsif RELOJ_50
	input         CLOCK_50,
`else
	input         CLK12M,
`endif
`ifdef UN_SOLO_LED
	output        LED,          // activo a nivel bajo, como en MiST
`else
	output  [7:0] LED,
`endif

	output [VGA_BITS-1:0] VGA_R,
	output [VGA_BITS-1:0] VGA_G,
	output [VGA_BITS-1:0] VGA_B,
	output        VGA_HS,
	output        VGA_VS,

`ifdef USE_HDMI
	output        HDMI_RST,
	output  [7:0] HDMI_R,
	output  [7:0] HDMI_G,
	output  [7:0] HDMI_B,
	output        HDMI_HS,
	output        HDMI_VS,
	output        HDMI_PCLK,
	output        HDMI_DE,
	inout         HDMI_SDA,
	inout         HDMI_SCL,
	input         HDMI_INT,
`endif

	input         SPI_SCK,
	inout         SPI_DO,
	input         SPI_DI,
	input         SPI_SS2,
	input         SPI_SS3,
	input         CONF_DATA0,

`ifdef I2S_AUDIO
	output        I2S_BCK,
	output        I2S_LRCK,
	output        I2S_DATA,
`endif
`ifdef I2S_AUDIO_HDMI
	output        HDMI_MCLK,
	output reg    HDMI_BCK,
	output reg    HDMI_LRCK,
	output reg    HDMI_SDATA,
`endif
`ifdef DELTASIGMA_AUDIO
	output        AUDIO_L,
	output        AUDIO_R,
`endif

`ifdef OSB_SERIE
	// puerto serie del Osborne en niveles TTL, reposo a 1 (para RS232 hace
	// falta un MAX3232 o similar)
	output        UART_TX,
	input         UART_RX,
`endif

	output [SDRAM_AW-1:0] SDRAM_A,  // la Calypso no tiene A12 (chip de 8 MB)
	inout  [15:0] SDRAM_DQ,
	output        SDRAM_DQML,
	output        SDRAM_DQMH,
	output        SDRAM_nWE,
	output        SDRAM_nCAS,
	output        SDRAM_nRAS,
	output        SDRAM_nCS,
	output  [1:0] SDRAM_BA,
	output        SDRAM_CLK,
	output        SDRAM_CKE
);

`ifdef CALYPSO
localparam SDRAM_AW = 12;
`else
localparam SDRAM_AW = 13;
`endif

`ifdef VGA_8BIT
localparam VGA_BITS = 8;
`elsif CALYPSO
localparam VGA_BITS = 4;
`else
localparam VGA_BITS = 6;
`endif

`ifdef RELOJ_12
localparam CLK_HZ = 32_000_000;      // 12 x 8 / 3
`elsif RELOJ_27
localparam CLK_HZ = 31_950_000;      // 27 x 71 / 60
`else
localparam CLK_HZ = 31_944_444;      // 50 x 23 / 36
`endif

`ifdef BIG_OSD
localparam bit BIG_OSD = 1;
`define SEP "-;",
`else
localparam bit BIG_OSD = 0;
`define SEP
`endif

`include "build_id.v"
localparam CONF_STR = {
	"OSBORNE;;",
	"S0U,IMGDSK,Drive A:;",
	"S1U,IMGDSK,Drive B:;",
	`SEP
	"O12,Phosphor,Green,Amber,White;",
	"O34,Scanlines,Off,25%,50%,75%;",
	"O8,SCREEN-PAC (104 col),Off,On;",
	`SEP
	"O56,Serial speed,300/1200,600/2400,1200/4800,2400/9600;",
	`SEP
	"T0,Reset;",
	"V,",`BUILD_VERSION,"-",`BUILD_DATE
};

/////////////////  RELOJES  ///////////////////////
// clk_sys ~32 MHz: Z80 a clk_sys/8 (3,99 MHz en la máquina real)
// clk_vid = 2 x clk_sys: puntos a clk_vid/4 (15,97 MHz, 1024 por línea)
wire clk_sys, clk_vid, pll_locked;

pll pll(
`ifdef RELOJ_27
	.inclk0(CLOCK_27),
`elsif RELOJ_50
	.inclk0(CLOCK_50),
`else
	.inclk0(CLK12M),
`endif
	.c0(clk_sys),
	.c1(clk_vid),
	.locked(pll_locked)
);

/////////////////  MiST: SPI, OSD, DISCOS  /////////
wire [63:0] status;
wire  [1:0] buttons;
wire        scandoubler_disable, no_csync, ypbpr;
wire        ps2_kbd_clk, ps2_kbd_data;

wire [31:0] sd_lba;
wire  [1:0] sd_rd, sd_wr;
wire        sd_ack;
wire  [1:0] sd_ack_x;
wire  [8:0] sd_buff_addr;
wire  [7:0] sd_buff_dout;
wire  [7:0] sd_buff_din;
wire        sd_buff_wr;
wire  [1:0] img_mounted;
wire [63:0] img_size;

`ifdef USE_HDMI
wire        i2c_start, i2c_read, i2c_ack, i2c_end;
wire  [6:0] i2c_addr;
wire  [7:0] i2c_subaddr, i2c_dout, i2c_din;
`endif

user_io #(
	.STRLEN($size(CONF_STR)>>3),
	.SD_IMAGES(2),
	.FEATURES(32'h0 | (BIG_OSD << 13)))
user_io(
	.clk_sys(clk_sys),
	.clk_sd(clk_sys),
	.SPI_SS_IO(CONF_DATA0),
	.SPI_CLK(SPI_SCK),
	.SPI_MOSI(SPI_DI),
	.SPI_MISO(SPI_DO),
	.conf_str(CONF_STR),
	.status(status),
	.scandoubler_disable(scandoubler_disable),
	.ypbpr(ypbpr),
	.no_csync(no_csync),
	.buttons(buttons),
	.ps2_kbd_clk(ps2_kbd_clk),
	.ps2_kbd_data(ps2_kbd_data),
	.ps2_kbd_clk_i(1'b1),
	.ps2_kbd_data_i(1'b1),
`ifdef USE_HDMI
	.i2c_start(i2c_start),
	.i2c_read(i2c_read),
	.i2c_addr(i2c_addr),
	.i2c_subaddr(i2c_subaddr),
	.i2c_dout(i2c_dout),
	.i2c_din(i2c_din),
	.i2c_ack(i2c_ack),
	.i2c_end(i2c_end),
`endif
	.sd_lba(sd_lba),
	.sd_rd(sd_rd),
	.sd_wr(sd_wr),
	.sd_ack(sd_ack),
	.sd_ack_conf(),
	.sd_ack_x(sd_ack_x),
	.sd_conf(1'b0),
	.sd_sdhc(1'b1),
	.sd_dout(sd_buff_dout),
	.sd_dout_strobe(sd_buff_wr),
	.sd_din(sd_buff_din),
	.sd_din_strobe(),
	.sd_buff_addr(sd_buff_addr),
	.img_mounted(img_mounted),
	.img_size(img_size)
);

// user_io tiene un solo sd_lba para las dos unidades: se da el de la unidad
// que pide, con la misma prioridad que usa user_io (la de índice mayor).
// sd_ack_x dice a cuál está atendiendo.
wire [31:0] osb_lba[2];
wire  [7:0] osb_buff_din[2];
assign sd_lba      = (sd_rd[1] | sd_wr[1]) ? osb_lba[1] : osb_lba[0];
assign sd_buff_din = sd_ack_x[1] ? osb_buff_din[1] : osb_buff_din[0];

/////////////////  TECLADO  ///////////////////////
// Por la línea PS/2 serie de user_io (ver osb_ps2.v)
wire [10:0] ps2_key;
osb_ps2 osb_ps2(
	.clk(clk_sys),
	.reset(~pll_locked),
	.ps2_clk(ps2_kbd_clk),
	.ps2_data(ps2_kbd_data),
	.ps2_key(ps2_key)
);

/////////////////  RESET  /////////////////////////
`ifdef USE_HDMI
// Con HDMI el ARM configura el transmisor (IT6613) por I2C después de
// arrancar el core: la máquina espera 3 s para que se vea la pantalla de
// arranque (como MSX_MiST de mist-devel, 4d2e241)
reg [26:0] rst_cnt = 27'h5FFFFFF;
`else
reg [26:0] rst_cnt = 27'h1FFFFF;
`endif
reg        reset = 1;
always @(posedge clk_sys) begin
	if(~pll_locked)
`ifdef USE_HDMI
		rst_cnt <= 27'h5FFFFFF;
`else
		rst_cnt <= 27'h1FFFFF;
`endif
	else if(status[0] | buttons[1])
		rst_cnt <= 27'hFFFF;
	else if(rst_cnt != 0)
		rst_cnt <= rst_cnt - 1'd1;

	reset <= (rst_cnt != 0);
end

/////////////////  MÁQUINA  ///////////////////////
wire        ce_pix, hs, vs, hblank, vblank;
wire  [7:0] video;
wire        speaker;
wire  [1:0] fdd_led;
wire        ser_txd, ser_rts_n;

`ifdef OSB_SERIE
wire ser_rxd = UART_RX;
assign UART_TX = ser_txd;
`else
wire ser_rxd = 1'b1;
`endif

wire [15:0] ext_addr;
wire  [7:0] ext_din, ext_dout;
wire        ext_rd, ext_wr, ext_ack, ext_free;

`ifdef RAM_SDRAM
localparam EXT_RAM = 1;
`else
localparam EXT_RAM = 0;
`endif

osborne1 #(.EXT_RAM(EXT_RAM)) osborne1
(
	.clk_sys(clk_sys),
	.clk_vid(clk_vid),
	.reset(reset),

	.screenpac(status[8]),

	.ps2_key(ps2_key),

	.ce_pix(ce_pix),
	.hsync(hs),
	.vsync(vs),
	.hblank(hblank),
	.vblank(vblank),
	.video(video),

	.speaker(speaker),

	.serial_cfg(status[6:5]),
	.ser_rxd(ser_rxd),
	.ser_txd(ser_txd),
	.ser_cts_n(1'b0),
	.ser_dcd_n(1'b0),
	.ser_ri_n(1'b1),
	.ser_rts_n(ser_rts_n),

	.img_mounted(img_mounted),
	.img_readonly(1'b0),
	.img_size(img_size),
	.sd_lba(osb_lba),
	.sd_rd(sd_rd),
	.sd_wr(sd_wr),
	.sd_ack(sd_ack_x),
	.sd_buff_addr(sd_buff_addr),
	.sd_buff_dout(sd_buff_dout),
	.sd_buff_din(osb_buff_din),
	.sd_buff_wr(sd_buff_wr),

	.fdd_led(fdd_led),

	.ext_addr(ext_addr),
	.ext_din(ext_din),
	.ext_rd(ext_rd),
	.ext_wr(ext_wr),
	.ext_dout(ext_dout),
	.ext_ack(ext_ack),
	.ext_free(ext_free),
	.ext_overflow()
);

/////////////////  SDRAM  /////////////////////////
`ifdef RAM_SDRAM
`ifdef MIST
localparam FAMILIA = "Cyclone III";
`elsif SIDI
localparam FAMILIA = "Cyclone IV E";
`else
localparam FAMILIA = "Cyclone 10 LP";
`endif

// Reloj de la SDRAM: clk_sys invertido, sacado por un registro DDR del pin,
// como en el NewBrain (doc/08-sdram.md de ese core): mismo tipo de camino que
// órdenes y datos, adelantado medio periodo.
altddio_out #(
	.extend_oe_disable("OFF"),
	.intended_device_family(FAMILIA),
	.invert_output("OFF"),
	.lpm_hint("UNUSED"),
	.lpm_type("altddio_out"),
	.oe_reg("UNREGISTERED"),
	.power_up_high("OFF"),
	.width(1)
) sdramclk_ddr (
	.datain_h(1'b0),
	.datain_l(1'b1),
	.outclock(clk_sys),
	.dataout(SDRAM_CLK),
	.aclr(1'b0),
	.aset(1'b0),
	.oe(1'b1),
	.outclocken(1'b1),
	.sclr(1'b0),
	.sset(1'b0)
);

wire [12:0] sdram_a;
assign SDRAM_A = sdram_a[SDRAM_AW-1:0];

osb_sdram #(.CLK_HZ(CLK_HZ)) sdram(
	.clk(clk_sys),
	.reset(~pll_locked),

	.SDRAM_A(sdram_a), .SDRAM_DQ(SDRAM_DQ),
	.SDRAM_DQML(SDRAM_DQML), .SDRAM_DQMH(SDRAM_DQMH),
	.SDRAM_nWE(SDRAM_nWE), .SDRAM_nCAS(SDRAM_nCAS),
	.SDRAM_nRAS(SDRAM_nRAS), .SDRAM_nCS(SDRAM_nCS),
	.SDRAM_BA(SDRAM_BA), .SDRAM_CKE(SDRAM_CKE),

	.a_addr(24'd0),
	.a_rd(1'b0),
	.a_dout(),
	.a_ack(),

	.b_addr({8'd0, ext_addr}),
	.b_din(ext_din),
	.b_rd(ext_rd),
	.b_wr(ext_wr),
	.b_dout(ext_dout),
	.b_ack(ext_ack),
	.b_free(ext_free)
);
`else
// Sin SDRAM: el chip queda deseleccionado
assign SDRAM_A    = '0;
assign SDRAM_DQ   = 16'bZ;
assign SDRAM_DQML = 1'b1;
assign SDRAM_DQMH = 1'b1;
assign SDRAM_nWE  = 1'b1;
assign SDRAM_nCAS = 1'b1;
assign SDRAM_nRAS = 1'b1;
assign SDRAM_nCS  = 1'b1;
assign SDRAM_BA   = 2'd0;
assign SDRAM_CLK  = 1'b0;
assign SDRAM_CKE  = 1'b0;
assign ext_dout   = 8'hFF;
assign ext_ack    = 1'b0;
assign ext_free   = 1'b0;
`endif

/////////////////  LEDS  //////////////////////////
`ifdef UN_SOLO_LED
assign LED = ~|fdd_led;
`else
assign LED = {6'd0, fdd_led};
`endif

/////////////////  VÍDEO  /////////////////////////
// Color del fósforo, el mismo que en MiSTer
wire [1:0] phos = status[2:1];
wire [7:0] R = (phos == 1) ? video : (phos == 2) ? video : {1'b0, video[7:1]} - {3'b0, video[7:3]};
wire [7:0] G = (phos == 1) ? {1'b0, video[7:1]} + {2'b0, video[7:2]} : video;
wire [7:0] B = (phos == 2) ? video : {2'b0, video[7:2]};

mist_video #(
	.COLOR_DEPTH(8),
	.SD_HCNT_WIDTH(11),
	.USE_BLANKS(1'b1),
	.OSD_COLOR(3'b010),
	.OUT_COLOR_DEPTH(VGA_BITS),
	.BIG_OSD(BIG_OSD))
mist_video(
	.clk_sys(clk_vid),
	.SPI_SCK(SPI_SCK),
	.SPI_SS3(SPI_SS3),
	.SPI_DI(SPI_DI),
	.R(R), .G(G), .B(B),
	.HBlank(hblank), .VBlank(vblank),
	.HSync(hs), .VSync(vs),
	.VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
	.VGA_VS(VGA_VS), .VGA_HS(VGA_HS),
	.ce_divider(3'd3),              // puntos a clk_vid/4
	.scandoubler_disable(scandoubler_disable),
	.no_csync(no_csync),
	.scanlines(status[4:3]),
	.ypbpr(ypbpr)
);

`ifdef USE_HDMI
// HDMI (SiDi128): siempre a 31 kHz y en RGB, con su propio scandoubler y OSD,
// aunque la VGA vaya a 15 kHz. El transmisor lo configura el ARM por I2C.
assign HDMI_RST = 1'b1;

i2c_master #(CLK_HZ) i2c_master (
	.CLK         (clk_sys),
	.I2C_START   (i2c_start),
	.I2C_READ    (i2c_read),
	.I2C_ADDR    (i2c_addr),
	.I2C_SUBADDR (i2c_subaddr),
	.I2C_WDATA   (i2c_dout),
	.I2C_RDATA   (i2c_din),
	.I2C_END     (i2c_end),
	.I2C_ACK     (i2c_ack),
	.I2C_SCL     (HDMI_SCL),
	.I2C_SDA     (HDMI_SDA)
);

mist_video #(
	.COLOR_DEPTH(8),
	.SD_HCNT_WIDTH(11),
	.USE_BLANKS(1'b1),
	.OSD_COLOR(3'b010),
	.OUT_COLOR_DEPTH(8),
	.BIG_OSD(BIG_OSD))
hdmi_video(
	.clk_sys(clk_vid),
	.SPI_SCK(SPI_SCK),
	.SPI_SS3(SPI_SS3),
	.SPI_DI(SPI_DI),
	.R(R), .G(G), .B(B),
	.HBlank(hblank), .VBlank(vblank),
	.HSync(hs), .VSync(vs),
	.VGA_R(HDMI_R), .VGA_G(HDMI_G), .VGA_B(HDMI_B),
	.VGA_VS(HDMI_VS), .VGA_HS(HDMI_HS),
	.VGA_DE(HDMI_DE),
	.ce_divider(3'd3),
	.scandoubler_disable(1'b0),
	.no_csync(1'b1),
	.scanlines(status[4:3]),
	.ypbpr(1'b0)
);
assign HDMI_PCLK = clk_vid;
`endif

/////////////////  SONIDO  ////////////////////////
wire signed [15:0] audio = speaker ? 16'sd8192 : -16'sd8192;

`ifdef I2S_AUDIO
i2s i2s (
	.reset(1'b0),
	.clk(clk_sys),
	.clk_rate(CLK_HZ),
	.sclk(I2S_BCK),
	.lrclk(I2S_LRCK),
	.sdata(I2S_DATA),
	.left_chan(audio),
	.right_chan(audio)
);
`ifdef I2S_AUDIO_HDMI
assign HDMI_MCLK = 1'b0;
always @(posedge clk_sys) begin
	HDMI_BCK   <= I2S_BCK;
	HDMI_LRCK  <= I2S_LRCK;
	HDMI_SDATA <= I2S_DATA;
end
`endif
`endif

`ifdef DELTASIGMA_AUDIO
// dac.vhd quiere la muestra sin signo
wire [15:0] audio_u = {~audio[15], audio[14:0]};
dac #(.C_bits(16)) dac_l (.clk_i(clk_sys), .res_n_i(1'b1), .dac_i(audio_u), .dac_o(AUDIO_L));
dac #(.C_bits(16)) dac_r (.clk_i(clk_sys), .res_n_i(1'b1), .dac_i(audio_u), .dac_o(AUDIO_R));
`endif

endmodule

`default_nettype wire
