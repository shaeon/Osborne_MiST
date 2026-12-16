// Simulación de la máquina con la RAM principal en SDRAM, como en MiST, SiDi
// y Calypso: osborne1 con EXT_RAM = 1, el controlador osb_sdram y el modelo
// de SDRAM que comprueba el protocolo. Los puertos son los de osborne1 menos
// el puerto ext_*, para usar el mismo banco de pruebas (sim/tb.cpp).
module osb_ext
(
	input         clk_sys,
	input         clk_vid,
	input         reset,
	input         screenpac,
	input  [10:0] ps2_key,
	output        ce_pix,
	output        hsync,
	output        vsync,
	output        hblank,
	output        vblank,
	output  [7:0] video,
	output        speaker,
	input   [1:0] serial_cfg,
	input         ser_rxd,
	output        ser_txd,
	input         ser_cts_n,
	input         ser_dcd_n,
	input         ser_ri_n,
	output        ser_rts_n,
	input   [1:0] img_mounted,
	input         img_readonly,
	input  [63:0] img_size,
	output [31:0] sd_lba[2],
	output  [1:0] sd_rd,
	output  [1:0] sd_wr,
	input   [1:0] sd_ack,
	input   [8:0] sd_buff_addr,
	input   [7:0] sd_buff_dout,
	output  [7:0] sd_buff_din[2],
	input         sd_buff_wr,
	output  [1:0] fdd_led,
	output reg [31:0] overflows,
	output reg [31:0] waits
);

wire [15:0] ext_addr;
wire  [7:0] ext_din, ext_dout;
wire        ext_rd, ext_wr, ext_ack, ext_free, ext_overflow;

osborne1 #(.EXT_RAM(1)) osborne1
(
	.clk_sys(clk_sys), .clk_vid(clk_vid), .reset(reset), .screenpac(screenpac),
	.ps2_key(ps2_key),
	.ce_pix(ce_pix), .hsync(hsync), .vsync(vsync), .hblank(hblank), .vblank(vblank), .video(video),
	.speaker(speaker),
	.serial_cfg(serial_cfg), .ser_rxd(ser_rxd), .ser_txd(ser_txd), .ser_cts_n(ser_cts_n),
	.ser_dcd_n(ser_dcd_n), .ser_ri_n(ser_ri_n), .ser_rts_n(ser_rts_n),
	.img_mounted(img_mounted), .img_readonly(img_readonly), .img_size(img_size),
	.sd_lba(sd_lba), .sd_rd(sd_rd), .sd_wr(sd_wr), .sd_ack(sd_ack),
	.sd_buff_addr(sd_buff_addr), .sd_buff_dout(sd_buff_dout), .sd_buff_din(sd_buff_din),
	.sd_buff_wr(sd_buff_wr),
	.fdd_led(fdd_led),
	.ext_addr(ext_addr), .ext_din(ext_din), .ext_rd(ext_rd), .ext_wr(ext_wr),
	.ext_dout(ext_dout), .ext_ack(ext_ack), .ext_free(ext_free), .ext_overflow(ext_overflow)
);

wire [12:0] A;
wire [15:0] DQ;
wire        DQML, DQMH, nWE, nCAS, nRAS, nCS, CKE;
wire  [1:0] BA;

osb_sdram #(.CLK_HZ(31_944_444)) sdram
(
	.clk(clk_sys), .reset(reset),
	.SDRAM_A(A), .SDRAM_DQ(DQ), .SDRAM_DQML(DQML), .SDRAM_DQMH(DQMH),
	.SDRAM_nWE(nWE), .SDRAM_nCAS(nCAS), .SDRAM_nRAS(nRAS), .SDRAM_nCS(nCS),
	.SDRAM_BA(BA), .SDRAM_CKE(CKE),
	.a_addr(24'd0), .a_rd(1'b0), .a_dout(), .a_ack(),
	.b_addr({8'd0, ext_addr}), .b_din(ext_din), .b_rd(ext_rd), .b_wr(ext_wr),
	.b_dout(ext_dout), .b_ack(ext_ack), .b_free(ext_free)
);

sdram_model model
(
	.clk(clk_sys), .A(A), .DQ(DQ), .DQML(DQML), .DQMH(DQMH),
	.nWE(nWE), .nCAS(nCAS), .nRAS(nRAS), .nCS(nCS), .BA(BA), .CKE(CKE)
);

// contadores para el banco de pruebas
initial begin overflows = 0; waits = 0; end
always @(posedge clk_sys) begin
	if(ext_overflow) overflows <= overflows + 1;
	if(osborne1.mem_rd & ~osborne1.wait_n) waits <= waits + 1;
end


// estadística: lecturas con espera y por qué
reg [7:0]  wcnt; reg [31:0] nrd, nwt; integer shown = 0;
reg [15:0] t1_a; reg [7:0] since_a;
initial begin nrd = 0; nwt = 0; end
always @(posedge clk_sys) begin
	if(osborne1.addr != t1_a) begin t1_a <= osborne1.addr; since_a <= 0; end
	else if(since_a != 8'hFF) since_a <= since_a + 1'd1;
	if(osborne1.mem_rd_stb) begin nrd <= nrd + 1; wcnt <= 0; end
	else if(osborne1.mem_rd & ~osborne1.wait_n) wcnt <= wcnt + 1'd1;
	// la CPU solo se para si WAIT está bajo en el flanco de CEN del final de
	// T2: eso son las esperas de 8 ciclos o más
	if(osborne1.old_mem_rd & ~osborne1.mem_rd & wcnt >= 6) begin
		nwt <= nwt + 1;
		if(shown < 12) begin
			shown = shown + 1;
			$display("espera %0d ciclos A=%04x m1=%0d desde_dir=%0d", wcnt, osborne1.addr, ~osborne1.m1_n, since_a);
		end
	end
end
endmodule
