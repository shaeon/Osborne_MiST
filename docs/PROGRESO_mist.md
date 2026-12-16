# Osborne_MiST: progreso

## Primera versión (16/12/2026)

- Carpeta mist/: top común (mist/rtl/osborne_mist_top.sv) con mist-modules de
  teiram como submódulo, y un proyecto por placa generado con
  mist/tools/gen_boards.py (pines del NewBrain y, para la SiDi128, de
  MSX_MiST_OSD)
- RAM principal en SDRAM en MiST, SiDi y Calypso (66 M9K, no cabe la máquina
  en block RAM): osborne1 con EXT_RAM = 1, controlador de SDRAM del NewBrain
  (osb_sdram.v), copia de F000-FFFF en block RAM para el vídeo, WAIT para la
  CPU, cola de escritura de una entrada
- Primera versión: la lectura se pedía con MREQ/RD y el T80 los activa al
  final de T1, así que todas las lecturas esperaban un T-estado (26 % del
  tiempo parada). Ahora se pide al cambiar la dirección (principio de T1): la
  CPU se para en un 2 % de las lecturas (refrescos y escrituras pendientes)
- SiDi128 y Poseidon: RAM en block RAM como en MiSTer. SiDi128 con HDMI (31 kHz
  siempre, 3 s de espera al arrancar para el transmisor), audio I2S también
  por HDMI, y puerto serie en UART_TX/UART_RX
- Simulación mist/sim/build_ext.sh: CP/M DD y SD, SAVE en B: con resultado idéntico
  a block RAM (pantalla e imagen), DDT llenando 0100-CFFF; 0 errores de
  protocolo del modelo de SDRAM, copia de vídeo igual a la SDRAM
- Calypso: SDRAM_A de 12 bits (su SDRAM no tiene A12)
- build_mist.yml compila las cinco placas en paralelo y guarda los RBF en
  releases/; sync.yml se trae cada noche el repositorio principal
- Sin probar en las placas
- Repositorio aparte (shaeon/Osborne_MiST), como el de la Chameleon96: el
  parámetro EXT_RAM de osborne1 y el cambio de sim/tb.cpp están en el
  principal; aquí solo mist/, los workflows y README_mist.md

## Pendiente

- Probar en las placas: arranque de CP/M, DIR/SAVE/PIP en las de SDRAM, HDMI
  de la SiDi128, sonido
- Puerto serie en MiST, SiDi, Calypso y Poseidon si se decide en qué pines
