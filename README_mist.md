# Osborne 1 para MiST, SiDi, SiDi128, Calypso y Poseidon

*English summary below.*

Este repositorio es la versión para las **placas tipo MiST** del core Osborne 1
de [shaeon/Osborne_MiSTer](https://github.com/shaeon/Osborne_MiSTer). La
máquina (`rtl/`) es la misma: este repositorio lleva todo el de MiSTer más la
carpeta `mist/`. Los `README.md` y `README_es.md` son los del repositorio
principal y explican el core; este fichero solo cubre lo propio de las placas
tipo MiST.

Las imágenes de disco se montan desde la SD con el OSD del firmware de MiST
como unidades A: y B:, en lectura y escritura.

## Placas y ficheros

| Placa | FPGA | RAM principal | Quartus | RBF |
|---|---|---|---|---|
| MiST | Cyclone III EP3C25 | SDRAM | 13.1 | `Osborne_AAAAMMDD_mist.rbf` |
| SiDi | Cyclone IV E EP4CE22 | SDRAM | 17.0 | `Osborne_AAAAMMDD_sidi.rbf` |
| SiDi128 | Cyclone 10 LP 10CL120 | block RAM | 17.0 | `Osborne_AAAAMMDD_sidi128.rbf` |
| Calypso | Cyclone 10 LP 10CL025 | SDRAM | 17.0 | `Osborne_AAAAMMDD_calypso.rbf` |
| Poseidon | Cyclone IV GX EP4CGX150 | block RAM | 17.0 | `Osborne_AAAAMMDD_poseidon.rbf` |

Los RBF están en `releases/`, con la placa al final del nombre como hace
Manuel Teira con los de la Chameleon96. En `releases/` solo hay RBF de estas
placas: los de la DE10-Nano se quitan al sincronizar.

## Dónde va la RAM

La máquina entera en block RAM pide unos 610 Kbit (64 KB de RAM, 4 KB de ROM,
generador de caracteres, RAM de atributos y los búferes de la disquetera), y
la MiST, la SiDi y la Calypso tienen 66 bloques M9K (~600 Kbit), sin contar
lo que gastan el OSD y el scandoubler. En esas tres la RAM principal va a la
SDRAM: `osborne1` con `EXT_RAM = 1` (el parámetro está en el repositorio
principal; con `EXT_RAM = 0`, lo de MiSTer, no cambia nada).

- El vídeo lee de una copia de F000-FFFF en block RAM que se escribe a la vez
  que la SDRAM, así que la pantalla nunca compite con la CPU.
- La lectura se pide a la SDRAM en cuanto el Z80 pone una dirección nueva en
  el bus, al principio de T1, sin esperar a MREQ/RD. El dato está antes de que
  el T80 mire WAIT al final de T2 y la CPU casi nunca espera: en simulación se
  para un T-estado en un 2 % de las lecturas (cuando coincide con un refresco
  o una escritura pendiente), menos de un 0,5 % de velocidad.
- Las escrituras van a una cola de una entrada y salen antes que cualquier
  lectura posterior; una escritura invalida el dato leído por adelantado.
- El controlador de SDRAM (`mist/rtl/osb_sdram.v`) y el modelo de simulación
  son los del core NewBrain.

La SiDi128 y la Poseidon tienen block RAM de sobra y la RAM se queda dentro,
igual que en MiSTer.

## Placas

**Relojes.** clk_sys de ~32 MHz y clk_vid al doble, del mismo PLL: 27 MHz x
71/60 en MiST y SiDi (31,95 MHz), 12 MHz x 8/3 en Calypso (32,00 MHz) y
50 MHz x 23/36 en Poseidon y SiDi128 (31,944 MHz, como en MiSTer).

**Vídeo.** La misma señal de 15,6 kHz de MiSTer, por `mist_video`: a 31 kHz
con el scandoubler o a 15 kHz con sincronismo compuesto según la
configuración del firmware, con scanlines. VGA de 6 bits (4 en Calypso, 8 en
SiDi128). La SiDi128 saca además HDMI, siempre a 31 kHz y con el sonido por
I2S; el transmisor lo configura el ARM, y por eso la máquina espera 3 s tras
encender, como el core de MSX.

**Sonido.** El altavoz sale por I2S (Calypso, Poseidon, SiDi128) y por
sigma-delta (MiST, SiDi, SiDi128).

**Puerto serie.** En la SiDi128 la ACIA va a los pines UART_TX/UART_RX (TTL,
sin líneas de módem). En las demás placas no hay pines libres fijos y el
puerto no se saca.

**OSD.** Unidades A: y B:, fósforo, scanlines, SCREEN-PAC, velocidad del
puerto serie y Reset. La tecla F10 sigue siendo el RESET del panel.

**Calypso.** Su SDRAM no tiene A12 (chip de 8 MB), así que el top solo saca
SDRAM_A[11:0] en esa placa.

## Estructura

```
mist/
  files.qip                ficheros comunes (la máquina de rtl/ y lo de mist/rtl)
  mist-modules/            submódulo: teiram/mist-modules
  rtl/osborne_mist_top.sv  top común; la placa se elige con una macro
  rtl/osb_sdram.v          controlador de SDRAM (el del NewBrain)
  rtl/osb_ps2.v            teclado por la línea PS/2 de user_io (el del NewBrain)
  sim/                     simulación con la SDRAM (build_ext.sh)
  tools/gen_boards.py      genera los proyectos de cada placa
  mist/ sidi/ sidi128/ calypso/ poseidon/   proyecto, PLL y .sdc de cada placa
```

Los proyectos de cada placa (`.qsf`, `.sdc`, `pll.v`) salen de
`mist/tools/gen_boards.py`, a partir de las asignaciones de pines del core
NewBrain (MiST, SiDi, Calypso, Poseidon) y de MSX_MiST_OSD (SiDi128). Para
regenerarlos hacen falta esos dos repositorios:

```
python3 mist/tools/gen_boards.py <ruta a newbrain> <ruta a MSX_MiST_OSD> mist
```

## Compilación

Hay que clonar con `--recursive` (submódulo `mist/mist-modules`), o después
del clon `git submodule update --init`.

En local: abre `mist/<placa>/Osborne_<placa>.qpf`, con Quartus II 13.1 para
MiST y Quartus Prime Lite 17.0 o posterior para las demás.

`.github/workflows/build_mist.yml` compila las cinco placas en paralelo (MiST
con `raetro/quartus:13.1`, las demás con `raetro/quartus:17.0`):

- En cada push a `main` (o al lanzarlo a mano o desde la sincronización)
  compila, deja los RBF y los informes en *Actions* y, si han compilado todas,
  guarda los cinco `releases/Osborne_AAAAMMDD_<placa>.rbf` en un solo commit.
- Al subir una etiqueta `v*` añade los RBF a la Release.
- En los pull requests solo compila.

Resultado con Quartus 13.1.4 (MiST) y 17.0.2 (las demás), todos los relojes
con holgura positiva:

| Placa | Lógica | Memoria | Peor setup |
|---|---|---|---|
| MiST | 27 % | 37 % | +4,8 ns |
| SiDi | 30 % | 37 % | +4,7 ns |
| Calypso | 27 % | 33 % | +4,1 ns |
| Poseidon | 4 % | 11 % | +6,8 ns |
| SiDi128 | 6 % | 22 % | +5,1 ns |

## Simulación con la SDRAM

```
cd mist/sim
./build_ext.sh
./obj_ext/vsim -a disco.img -b otro.img -t 9 -k 1.0 $'\n' -k 5.0 $'\x1b' -k 6.5 $'dir b:\n'
```

Usa el banco de pruebas del repositorio principal (`sim/tb.cpp`, compilado con
`-DEXT`) con la máquina, el controlador de SDRAM y un modelo de SDRAM que
comprueba el protocolo. Al final dice los errores de protocolo, las paradas de
la CPU por espera y si la copia de vídeo coincide con la SDRAM. Comprobado así:

- Arranque de CP/M desde doble y simple densidad, `DIR B:`.
- Con la misma secuencia de teclas, la pantalla y la imagen de B: escrita
  quedan idénticas con la RAM en block RAM y en SDRAM (`SAVE` en B:).
- `DDT` llenando 0100-CFFF: la memoria queda escrita entera.
- Cero errores de protocolo, copia de vídeo igual a la SDRAM, CPU parada un
  T-estado en un 2 % de las lecturas.

Sin probar en las placas todavía.

## Sincronización con el repositorio principal

`.github/workflows/sync.yml` se ejecuta cada noche (03:23 UTC) y se puede
lanzar a mano desde *Actions > Sync > Run workflow*:

1. Trae `main` de shaeon/Osborne_MiSTer y lo mezcla con `main`.
2. Los conflictos en `releases/` se resuelven solos quitando el fichero.
3. Quita de `releases/` todo RBF que no sea de estas placas.
4. Sube el resultado y lanza la compilación (`build_mist.yml`).

Este repositorio no cambia ningún fichero del principal (solo añade `mist/`,
los workflows y este README), así que no debería haber conflictos. Si los
hay, el workflow para y el resumen dice qué ficheros son. Se resuelve a mano:

```
git remote add upstream https://github.com/shaeon/Osborne_MiSTer.git
git fetch upstream
git merge upstream/main
git rm releases/Osborne_*[0-9].rbf     # si ha entrado algún RBF de la DE10-Nano
git commit
git push
```

El `build.yml` del repositorio principal viene en la sincronización pero aquí
no se ejecuta (solo corre en shaeon/Osborne_MiSTer).

## Créditos

- Core Osborne 1: Shaeon (Carlos Palmero), a partir del proyecto de Jeremy
  Soller (jackpot51). Ver `README_es.md`.
- mist-modules: comunidad de MiST-devel, fork de Manuel Teira (teiram),
  [teiram/mist-modules](https://github.com/teiram/mist-modules).
- Controlador de SDRAM, teclado PS/2 y asignaciones de pines: del core
  NewBrain de Shaeon; los de la SiDi128, de MSX_MiST_OSD.
- Al **Retro-Wiki FPGA-dev Team**, en especial a **Ron, Manuel (teiram), Somhi,
  Roderick, Rampa, Kyp y Benito**, por su ayuda y su paciencia.

Partes de esta versión se desarrollaron con la ayuda de Claude (Anthropic),
usado para código, simulación y documentación. El acceso a Claude lo
proporcionó Advanced Computer Trading, S.L. (actsl.com).

---

## English summary

Build of the Osborne 1 core from
[shaeon/Osborne_MiSTer](https://github.com/shaeon/Osborne_MiSTer) for the
MiST-style boards: MiST, SiDi, SiDi128, Calypso and Poseidon. The machine is
unchanged; `mist/` holds a common top level, teiram's mist-modules
(submodule) and one Quartus project per board.

- On MiST, SiDi and Calypso the 64 KB of main RAM go to the SDRAM, with a
  block RAM copy of the video memory; reads start as soon as the Z80 puts an
  address on the bus, so the CPU almost never waits. SiDi128 and Poseidon keep
  the RAM in block RAM. SiDi128 also has HDMI and the serial port on its UART
  pins.
- RBF files: `releases/Osborne_YYYYMMDD_<board>.rbf` (these boards only).
- `sync.yml` merges the main repository every night, drops other RBF files
  and starts `build_mist.yml`, which builds the five boards (Quartus 13.1 for
  MiST, 17.0 for the rest) and commits the RBF files to `releases/` on `main`.
- Clone with `--recursive`.

Not tested on the boards yet.
