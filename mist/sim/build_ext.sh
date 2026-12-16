#!/bin/bash
# Simulación con la RAM principal en SDRAM (MiST, SiDi, Calypso): la máquina
# (osborne1 con EXT_RAM = 1), el controlador osb_sdram y el modelo de SDRAM
# que comprueba el protocolo, con el banco de pruebas de ../../sim (tb.cpp).
#
# Uso: cd mist/sim && ./build_ext.sh
#      ./obj_ext/vsim -a disco.img -b otro.img -t 9 -k 1.0 $'\n' ...
#      (mismas opciones que ../../sim/obj/vsim; ejecutar desde una carpeta
#       con rom/ enlazada, por ejemplo esta)
# Al terminar dice los errores de protocolo, las paradas de la CPU por espera
# y si la copia de vídeo coincide con la SDRAM.
set -e
S=../../sim
R=../../rtl
# t80s.v sale de convertir el T80 con GHDL; lo hace ../../sim/build.sh
[ -f $S/t80s.v ] || (cd $S && ./build.sh)
ln -sfn ../../rom rom
verilator --savable --cc --exe --build -O3 --x-assign fast --x-initial fast -j 4 --top-module osb_ext +1364-2005ext+v \
  -Wno-fatal -Wno-lint -Wno-style -CFLAGS "-O2 -DEXT" -Mdir obj_ext $S/pub.vlt pub_ext.vlt $S/t80s.v \
  $R/pia6821.sv $R/acia6850.sv $R/osb_keyboard.sv $R/wd1793.sv $R/osborne1.sv \
  ../rtl/osb_sdram.v sdram_model.v osb_ext.sv $(realpath $S/tb.cpp) -o vsim
