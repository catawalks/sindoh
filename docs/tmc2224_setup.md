# TMC2224 driver set-up in Sindoh's motion programs

Read 2026-11-24 from the motion programs (disassembled on the PC, never
run): the 3DWOX 1's (`RODUP_220111_1`), the owner's 1X copy, the 2X's and
the 7X's. Nothing was sent to a driver.

## Which printers have which drivers

- **DP200 line:** Allegro A4982 only. The program carries the TMC2224
  functions (shared source) but none of the select pins or the board
  check, so nothing calls them on a DP200.
- **3DWOX 1:** two boards. At start-up the program reads the
  board-select pin `gp_pcb_select` (GPIO bank 2 pin 0). **Corrected
  2026-12-01** (two independent intakes of `RODUP_220111_1` agree; this
  page had the two the other way round): the program's read value 1
  prints "Old Board (Allegro)" (`mech_motor_phase_init` 0x16e7c0): the
  A4982 board, no set-up, both microstep pins high, the database's
  motor current offsets. Any other value: "New Board (Trinamic)",
  TMC2224 drivers set up as below, all five offsets forced to 99 (the
  database's are not read), and the model code gets bit `0x00800000`
  ("Machine Revision"; the FM program prints "NEW BD" for it). Whether
  the program's `gpio_read` returns the pin level or its inverse was
  read 2026-12-08: the level itself. **Confirmed on a printer 2026-12-30**
  for the Trinamic board: the pin reads low, and the driver port had sent
  exactly the 128 bytes of the set-up below
  ([3dwox1.md](3dwox1.md), third unit). High = A4982 is not confirmed.
- **1X, 2X, 7X:** TMC2224 drivers (no board check), set up as below.
- **No other driver chip** appears in any program we have: no TMC2208,
  2209, 2130, 5160, DRV88xx or other Allegro part.

The A4982 needs nothing written: its current is the VREF pin (the
filtered PWM the Klipper port already drives) and its microsteps are the
MS pins.

## The link

- **Port:** Linux `/dev/ttyS2`, 115200 baud, 8N1, raw (`c_iflag`
  IGNPAR, `c_cflag` B115200 | CS8 | CREAD | CLOCAL, `VMIN` 1).
  **(our note)** On the DP200 board `ttyS2` is the power-management MCU's
  link at 9600 (sindoh-klipper `docs/hardware_notes.md`); on the TMC
  boards the same port carries the driver bus. Each board wires it its own way.
- **Which driver:** a decoder (enable `gp_motor_dec_en` /
  `gp_motor_decoder`) and three select lines put one driver's PDN_UART
  pin on the port. `UART_motorSelect(n)`: decoder enable 1, short wait,
  enable 0, then the select lines to n (select_0 = bit 0, select_1 =
  bit 1, select_2 = bit 2).

  | | Enable | select_0 | select_1 | select_2 |
  |---|---|---|---|---|
  | 3DWOX 1 | bank 3 pin 23 | bank 3 pin 29 | bank 3 pin 30 | bank 3 pin 31 |
  | 1X (Linux GPIO numbers, [1x.md](1x.md)) | 152 | 146 | 147 | 149 |

- **Write datagram** (`tmc2224_writeRegister`): the TMC22xx UART format,
  8 bytes: `05` (sync), `00` (slave address), register | `0x80`, the
  32-bit value high byte first, CRC8 (`swuart_calcCRC`, TMC's CRC over
  the first 7 bytes). The program then reads the 8 echoed bytes back
  (single-wire bus).
- **Read** (`tmc2224_readRegister`): the same, without data and the
  `0x80` bit; the driver answers with 8 bytes. The debug commands
  `settrinamic [motor] [reg] [data]` and `gettrinamic [motor] [reg]` use
  these.

## What it writes, per driver (`engine_motor_config`)

| Register | 3DWOX 1 (drivers 0-3) | 1X (drivers 0-7) | Meaning (TMC2224 datasheet; our reading) |
|---|---|---|---|
| `0x00` GCONF | `0x141` on all | `0x145` on drivers 4 and 5, `0x141` on the rest | `I_scale_analog` (VREF sets the current scale), `pdn_disable` (UART on the PDN pin), `multistep_filt`; `0x145` adds `en_spreadCycle` |
| `0x10` IHOLD_IRUN | `0x1F1F` | `0x1F1F` | run and hold current at 31/31 (full scale of VREF), IHOLDDELAY 0 |
| `0x70` PWMCONF | `0xC80C0E24` | `0xC80C0E24` | StealthChop: PWM_OFS 36, PWM_GRAD 14, autoscale and autograd on, PWM_REG 8, PWM_LIM 12 |
| `0x13` TPWMTHRS | 38, 38, 47, 75 | 44, 44, 44, 58, 75, 75, 75, 75 | StealthChop to SpreadCycle switch speed |

Not written: CHOPCONF (GCONF's `mstep_reg_select` is 0, so the
microsteps come from the MS pins, which the program sets) and the
current itself (VREF, from the motor current PWM and the database
offsets).

On the 1X and 2X the program's motor numbers are X1 0, X2 1, Y 2, Z 3,
E1 4, E2 5, C1 6, C2 7 (the cartridge feeds). So the two in
SpreadCycle are the extruders. `engine_motor_z_TPWMTHRS` re-selects
motor 3 (Z) and writes TPWMTHRS 58 again. The select code on the three
GPIO lines is not that number (corrected 2026-12-11; the table per
board is in [1x.md](1x.md)): a 1X has drivers at select codes 0, 2, 3,
4 and 6 (sindoh-klipper `tools/x1_tmc.py`, found on the machine
2026-11-21), which are X2, Y, Z, E2 and C2.

The 2X program (`PRIME_210419_2`) writes less: TPWMTHRS 58 and
IHOLD_IRUN 0x1F00 on all eight, GCONF 0x105 on E1 and E2 only, no
PWMCONF. The others keep the power-on GCONF 0x101.

## For the Klipper port

- **Klipper started after the stock program** (the 1X today, the warm
  takeover): the drivers are already set up; nothing to do.
- **Klipper started without it** (the DP200-style NAND install on a
  3DWOX 1 TMC board, the 1X cold start): the drivers stay at their
  power-on defaults (no `pdn_disable`, `I_scale_analog` as the OTP
  sets it, StealthChop thresholds unset). The four registers have to be
  written to each driver before Klipper runs. For the 1X that tool
  exists: sindoh-klipper `tools/x1_tmc.py setup --yes` (and `check`,
  which `x1_stage4.sh` runs at every start), not yet run on a printer
  that skipped the stock program. A 3DWOX 1 TMC board needs the same
  with its four drivers, 2-bit select and its own pins.
- On a 3DWOX 1, tell the boards apart first and write nothing on an
  A4982 board. Pin low = TMC2224 (confirmed on one printer); a TMC2224
  answering a read on `/dev/ttyS2` is a second test.
