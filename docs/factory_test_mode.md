# The factory test mode of the 1X and 2X

Sindoh's motion program on the 3DWOX 1X and 2X has a factory test
("jig") mode built in: endless motor and heater cycles for run-in, a
level sensor measurement, a nozzle chip writer, and a command
interpreter on a USB serial port that tests the mainboard on a
loop-back jig. This page is everything read about it, for anyone who
wants to try it.

**Where this comes from.** Read on a PC from the two stock motion
programs (1X and 2X; source file name `engineJigFT.c`), 2026-12-11.
**None of it has been run on a printer.** Checked a second time against
the program: the entry through `/dev/ttyUSB0`, the mode list, FM
commands 63 and 64, and the mode strings. What those two commands do in
the motion core was added on 2026-12-29: its stock firmware was run in
an emulator on a PC, in separate passes with the same result. The rest
is one reading pass.
Addresses are the 1X program's unless marked 2X; they are for finding
the routine again in the same firmware version. GPIO number = 32 x bank
+ bit (A = 0 ... H = 7).

It only exists while Sindoh's own program runs. Under
[sindoh-klipper](https://github.com/catawalks/sindoh-klipper) that
program is stopped, so nothing here is reachable there.

## How to get into it

- **Plug a USB serial adapter into the printer's USB port and power
  on.** At start the program opens `/dev/ttyUSB0`; if that works it
  goes into mode 9, the serial test interpreter, and skips the normal
  mechanical start-up. No setting is changed, so the next start without
  the adapter is normal again. The stock kernel of both printers (4.2.8)
  carries one USB serial driver, `ftdi_sio`, so the adapter has to be
  an **FTDI** one (checked on a 1X and a 2X).
- **`jigset N` on the program's console** (the serial debug console of
  the stock system) stores mode N in the database
  (`CONF_ENGINE_GENERAL.jigMode`; 0 to 12 on the 1X, 0 to 14 on the
  2X). The printer then starts in that mode **at every boot** until
  `jigset 0`. `jigstart`, `jigstop`, `jigshow` and `jigreset` go with
  it.
- The screen has service pages that talk to modes 7, 8 and 11 (message
  0x601); where the screen app opens them is not read.

## Talking to mode 9

115200 baud, raw. Each command is one line ending in LF, written
between ampersands, such as `&ramsize&`; case does not matter. Answers
are text between dollar signs: `$OK$`, `$NG$`, `$READY$`. Until it is
addressed the printer sends `$PING$` about once a second. The first
command has to be `&response&` (answer `$READY$`); the command table
below works after that.

## Read this before trying anything

- **Never send `&motorrun1x&` or `&motorrun2x&`, or type `ftm` on the
  console, on an assembled printer.** They drive the motors a fixed
  distance with **no sensor stop**: X 200 mm toward its home end, the
  bed 199 mm forward and 6.25 mm down, all at once, then everything
  back. Unless X and the bed start far enough from those ends, they run
  into their end stops. On a 2X the two heads have their homes at
  opposite walls: after pushing against the walls, the way back drives
  them 200 mm **toward each other** (inferred, like all directions
  here). With filament loaded, the extruder and feed motors pull it back
  up to 35 mm and push it in again; the routine has no temperature
  check.
- **`&x1motor&` to `&e2motor&` and the console's `ftgohome` move too**:
  one motor, up to 40 mm (X, Y), 1.25 mm (Z) or 7 mm (filament), and
  they stop at a change of that motor's own sensor only. "Find home" is
  the test's name for it: Y and Z go **away** from home.
- **`&response&` turns 40 pads into plain GPIO** for the loop-back
  tests. On a jig those pads go to test points; on a complete printer
  they are heater, fan, clutch and solenoid lines, and the tests then
  drive them. The pad change lasts until the next power cycle.
- **`&heateron&` switches the bed and nozzle full on** (targets 150 and
  280) and nothing in the test switches them off. Power off is the only
  stop.
- **Modes 6, 7, 10 and 14 heat** (220, 200, 80 and 270) and the cycle
  modes move **right after boot**, with no homing first in some of
  them. Mode 8 homes Z, so nothing may be on the bed.
- **Things that stay written**: `&setmac&` writes the MAC address into
  the U-Boot environment, `&ethercheck&` overwrites
  `/etc/network/interfaces`, mode 11 writes the nozzle's memory chip,
  `&snapshotver&` runs Sindoh's `/snapshot_version.sh -v`, and `jigset`
  and the cycle counters write the database. The full list is under
  "Persistent writes".
- The harmless ones, as read: `&ramsize&`, `&sendmac&`, `&wifi&`,
  `&camera&`, `&playback&`, `&motordriver&` / `&motordriver1x&` (they
  only read each driver over its UART), `&uitouch&`, `&thermibd1&`.
- Keep a copy of the database (`karas.db`) before the first `jigset`.

## Three things worth knowing

- `jigEnabled` starts as 1 in both programs. Once a mode is set in the
  database, the cycling modes move right after boot; `jigstop` only
  pauses them.
- FM commands 63 and 64 are the test's "rotate" and "find home"; the
  motion program sends only a motor mask (block word 0x2a0). The moves
  themselves are in the motion core's firmware: next section.
- The 1X's driver check (`&motordriver1x&`) skips motors 0, 4 and 6:
  the 1X board has the X2, Y, Z, E2 and C2 drivers only.

## What "rotate" and "find home" do to the motors

Read and emulated 2026-12-29, the same on the 1X and 2X firmware. **Not
tried on a machine**; the directions are inferred from the direction bit
stock uses for homing.

| | FM command 64, "find home" | FM command 63, "rotate" |
|---|---|---|
| Used by | `&x1motor&` ... `&e2motor&`, `ftgohome` | `&motorrun1x&`, `&motorrun2x&`, `ftm` |
| Moves | one pass | one pass, then the same way back |
| First direction | X toward home; Y and Z away from home; E and C (cartridge feed) pull back | the same |
| Length | at most 3,200 pulses (C 1,536): X 40 mm, Y 39.8, Z 1.25, E and C 7.0 | 16,000 pulses (C 7,680): X 200 mm, Y 199, Z 6.25, E and C 35; half for E and C with `&motorrun2x&` |
| Rate, no ramp | at most 9,900 pulses/s for X, Y, Z, 12,376 for E, 6,188 for C | at most 3,094 pulses/s, about 5 s each way |
| Stops early | at the first change, either way, of a selected motor's own input | **never** |
| Result | +1 in the byte of the motor whose input changed | number of changes on 10 inputs and 4 encoder counters |

- All selected motors step together, at the pace of the slowest one. In
  command 64 the first motor that stops, stops all.
- Command 63 counts a change after 11 passes in a row away from the last
  accepted value. The count bytes wrap at 255. The test asks for more
  than 17 changes per input, which fits a bench with loose motors and
  not an assembled printer (our reading).
- The own input is the home sensor for X, Y and Z and the filament
  sensor for E and C.
- Command 64 with an empty mask never ends.
- Neither command switches a motor's enable line. The motion program
  does that first (FM command 36) and puts the old state back after it.
  On the 1X that call leaves X1, E1 and C1 off.

A caveat on the routine names below: a few library calls were named by
their use and not by a symbol (a clock read before the queue receive,
`errno` compared with "timed out", a string compare in `&response&`).

## Layout of the code

`engine_doJigJob` 0x1c5f7c is only a dispatcher on `sindoh_Constraints[0x9ec]` (= jigMode). The unnamed routines after it (source file `engineJigFT.c`):

| jigMode | Log string | 1X routine | 2X routine |
|---|---|---|---|
| 1 | Extruder Mode | 0x1c6eb0 (0x120) | 0x1be9b4 |
| 2 | Bushing Mode | 0x1c6d70 (0x140) | 0x1be874 |
| 3 | XMove Mode | 0x1c64cc (0x128) | 0x1bde80 |
| 4 | XMove Mode2 | 0x1c65f4 (0x130) | 0x1bdfa8 |
| 5 | XMove Mode3 | 0x1c6724 (0x130) | 0x1be0d8 |
| 6 | UPCs | 0x1c6fd0 (0x40) | 0x1bead4 |
| 7 | LEVELING 1 | 0x1c7010 (0xc8c) | 0x1bee00 |
| 8 | LEVELING 2 | 0x1c7c9c (0x844) | 0x1bfa98 |
| 9 | FTMODE (serial test interpreter) | 0x1c8914 (0x8028) | 0x1c0710 (0x8150) |
| 10 | XMove for Prime | 0x1c6994 (0x3dc) | 0x1be498 |
| 11 | NOZZLE_WRITE | 0x1c62cc (0x200) | 0x1bdc80 |
| 12 | YMOVE_KSLEE | 0x1c6854 (0x140) | 0x1be208 |
| 13 | YMOVE_YCKO (2X only) | - | 0x1be36c |
| 14 | RHEA Extruder Mode (2X only) | - | 0x1beb14 |

Helpers: FT answer writer 0x1c84e0 (2X 0x1c02e0), FT line reader 0x1c8650 (2X 0x1c044c), baud constant mapper 0x1c5d28, fan-lock watchdog 0x1d093c (2X 0x1c8860).

## Entry and result path

**Entry (all in `engine_thread` 0x1ae348; 2X 0x1a4a30)**
- 0x1ae558: `open("/dev/ttyUSB0", O_RDWR|O_NOCTTY|O_NONBLOCK)` into `fd_ttyUSB`. If fd > 0, 0x1ae5bc sets `sindoh_Constraints[0x9ec] = 9` ("ttyUSB open success->FT MODE").
- Otherwise jigMode is what `engine_loadDBValue` read at 0x181894: `CONF_ENGINE_General.jigMode` (2X 0x1d503c, field `[0xeb0]`).
- 0x1ae8ac: if jigMode != 0, the normal mechanical start-up is skipped ("Passing for Ignition due to JIGMODE") and `engine_doJigJob` is called at 0x1ae900; it never returns (2X 0x1a5084).
- Console `jigset N` (0x18f828): accepts 0..12 (2X 0..14), stores the field and **writes the database** `CONF_ENGINE_GENERAL.jigMode` (0x18f940), prints "Mode Configured, Please reset!". Its help text lists only 0..6.
- `jigEnabled` is written only by `jigstart` (0x18f9d0, sets 1) and `jigstop` (0x18fa18, sets 0). Modes 2, 3, 4, 5, 10, 12 test it; mode 1 does not.
- Other console commands (in `ENGINE_registerEngineCmd`): `jigreset` 0x18fa60, `jigshow` 0x18fae4, `leveljig` 0x190d38, `setjigsolenoid` 0x1884e4, `testmove` 0x18ef28, `settestparam` 0x1917c4, `showtestparam` 0x191444, `ftgohome` 0x194204, `ftm` 0x194578.

**UI request path — `JIGModeReqService` 0x1f5824** (called from the system-service dispatcher at 0x1f9a4c for message 0x601). Payload at message+6: byte 0 = request, bytes 1..4 = int parameter, byte 5 = nozzle (2 = second). It sends `{type, p1, p2, p3, nozzle}` with `SYMsgSend(dest)`; dest 0 = print engine queue (`router_register_queue(0, print_engine_queue)` at 0x1d18cc), dest 3 = JobMgr.

| req | sent | meaning in the engine |
|---|---|---|
| 2 | dest 3: type 400, p1 57 | not read further |
| 3 | 923, p1 = 0 (nozzle 2: 8) | HEATER01_ON / HEATER02_ON |
| 4 | 923, p1 = 1 (nozzle 2: 9) | HEATER01_OFF / HEATER02_OFF |
| 5 | 923, p1 = 2 | EXMOTOR_ON |
| 7 | 923, p1 = 3 | DISTANCE_START |
| 9 | dest 3: type 927, p1 0 | UI key (FT loop sets a local flag on 927 at 0x1c8c64) |
| 10 | 923, p1 = 7 (nozzle 2: 10) | HEATER0x_COOLDOWN |
| 11 | 923, p1 = 6 | send compensation value |
| 12 | 923, p1 = 5, p2 = int parameter | save compensation value |
| 13 | 923, p1 = 11 (nozzle 2: 12) | HEATER0x_CHANGE |
| 14 | 928: param 0 -> p1 2; param 1..3 -> p1 1, p2 = param; else "Error EEPROM Req" | nozzle EEPROM check / write |
| 6, 8, other | "Error JIG Req", nothing sent | |

**Result path.** The engine sends `SYMsgSend(1, {type 924/925/929, code, value})` to PrintMgr. `PrintMgrThread` 0x11335c logs "PM: MSG_SC_JIG_READY/START/RESULT", keeps the distance for code 0x200040a5 in 0x38eea0 and the compensation for 0x200040ad in 0x38eea4, and forwards the code. The dispatcher then calls **`JIGModeResultService` 0x1eee68** (0x1f9b4c, message 0x681). It reads the 4-byte code at message+6, switches on `code - 0x20004090`, and sends `SysUI_MsgSend(101, {1000, 0x681, 30-byte payload})`. Payload: [0] result type, [1] state, [2..5] value, [0x1d] nozzle (1 or 2).

| code | engine string | type | state | nozzle / value |
|---|---|---|---|---|
| 0x20004090 | (PM "JIG_READY") | 0 | 1 | |
| 0x20004091 | (PM "JIG_START") | 2 | 1 | |
| 0x20004092 | (PM "JIG_RESULT") | 1 | cartridge fields from `getCartInfo(0)` | |
| 0x20004098 / 99 | HEATER01 / 02 CHGDONE | 13 | 1 | 1 / 2 |
| 0x2000409a / 9b | HEATER02 STARTWARMING / WARMED | 3 | 0 / 1 | 2 |
| 0x2000409c / 9d | HEATER02 STARTCOOLING / COOLED | 10 | 0 / 1 | 2 |
| 0x2000409e / 9f | HEATER02 STARTOFF / OFFDONE | 4 | 0 / 1 | 2 |
| 0x200040a0 / a1 | HEATER01 STARTWARMING / WARMED | 3 | 0 / 1 | 1 |
| 0x200040a2 / a3 | HEATER01 STARTCOOLING / COOLED | 10 | 0 / 1 | 1 |
| 0x200040a4 | EXMOTORDONE | 5 | 0 | |
| 0x200040a5 | distance OK | 7 | 0 | value = `get_leveljig_distance_result` 0x11983c |
| 0x200040a6 / a7 | distance ERR1 (<2.0 mm) / ERR2 (>4.5 mm) | 7 | 1 / 2 | |
| 0x200040aa / ab | READY_TO_MOVE / CANNOT_MOVE | 6 | 0 / 1 | |
| 0x200040ac | FILARESET done | not forwarded to the UI | | |
| 0x200040ad | compensation value | 11 | 1 | value = `get_leveljig_compensation_result` 0x119860 |
| 0x200040ae / af | HEATER01 STARTOFF / OFFDONE | 4 | 0 / 1 | 1 |
| 0x200040c0 | (not sent by the jig code) | 9 | | value = `get_FT_fill_UI_color` |
| 0x200040d0 / d1 | nozzle write results | 14 | 1 | short 1 / 0 |
| 0x200040d2..d5 | nozzle check results | 14 | 0 | short 0..3 |

## Test commands

### Cycle modes (endless loops; each completed cycle increments the jig count)

Moves are host calls with (position or pulses, speed) in the engine's pulse units.

- **Mode 1 Extruder** (0x1c6eb0): forever `StepperRelativeMoveE(18353, 10788)`, 1 s, `StepperRelativeMoveE(-9176, 5394)`, 1 s, count 1. No pass/fail.
- **Mode 2 Bushing** (0x1c6d70): once `Stepper_jigmovexyhomeinit` (0x171840, FM command 24), then per cycle `Stepper_jigmovexyhome` (0x1717d0, FM command 23), count 2. Both send an all-zero 76-byte block and then set two position globals to 19468 and 427.
- **Mode 3 XMove** (0x1c64cc): `engine_initGoX1X2`, then `StepperAbsoluteMoveX1(-248)`, `(21016)`, count 3.
- **Mode 4 XMove2** (0x1c65f4): `StepperAbsoluteMoveX1(10384)`, then 14384 / 6384, count 4.
- **Mode 5 XMove3** (0x1c6724): `StepperAbsoluteMoveX1(0)`, then 16000 / 0, count 5.
- **Mode 12 YMOVE_KSLEE** (0x1c6854): `StepperMotorHolding(259)`, `engine_initGoX1X2`, `StepperMotorHolding(2)`, `StepperAbsoluteMoveY(0)`, then 16080 / 0, count 12.
- **Mode 10 XMove for Prime** (0x1c6994):
  - Setup: `StepperMotorHolding(257)`, `engine_initGoX1X2`, `mech_extruder_target_config(0, 80, 1)` and `(1, 80, 1)`, `engine_waitTemp(1)` and `(2)`, `mech_fan_control_config(0|1|4|5, 50)`.
  - Cycle: `StepperAbsoluteMoveX1_SPD(-248, 6187)`, `(21016, 6187)`, `StepperAbsoluteMoveX2_SPD(18600, 6187)`, `(-3056, 6187)`; reads the four nozzle and cooling fan lock lines; count 10.
  - **Fail** ("ERROR!!!!!" x3, `engine_emergencyStopProcess(999, 0)`) if `machine_status[0x30]` or `[0x34]` < 80 - 10 (0x1c6c68 / 0x1c6c88), or any lock line reads 1. Those fields hold milli-degrees elsewhere, so the 70 limit may never trigger.
- **Mode 6 UPCs** (0x1c6fd0): `mech_extruder_target_config(0, 220, 1)`, then loops `receive_UPC_status` forever. **Heats nozzle 1 to 220 with nothing else running.**

### Mode 7 LEVELING 1 (0x1c7010) — heater / extruder jig driven by the UI

Start: `Upc_IO_ec_off`, `mech_fan_control_config(8, 80)`, `(9, 80)`, `StepperMotorHolding(0)`. Loop: 1 s timed receive on the engine queue. On timeout it reads the status, runs the fan-lock watchdog, and steps two state machines (state words 0x2c71d0 nozzle 1, 0x2c71d4 nozzle 2):
- state 1: when `machine_status[4]` (nozzle 2: `[8]`) == 2, send WARMED.
- state 3: when that field != 2 and temperature `machine_status[0x30]` (`[0x34]`) <= 110999 m°C, send COOLED.
- state 5: when temperature <= 99999, fans off (`mech_fan_control_config(0|4, 0)`; nozzle 2: `1|5`), send OFFDONE.

Message 923, p1 (1X codes):

| p1 | name | action | answer (type 925) |
|---|---|---|---|
| 0 / 8 | HEATER01 / 02 ON | `mech_extruder_target_config(n, 200, 1)`, fan n 100 | STARTWARMING |
| 7 / 10 | COOLDOWN | target 110 on, fans n and 4+n 100 | STARTCOOLING |
| 1 / 9 | OFF | `mech_extruder_target_config(n, 20, 0)`, fans 100 | STARTOFF |
| 11 / 12 | CHANGE | target 0 off, fans 0, state -1 | CHGDONE |
| 2 | EXMOTOR_ON | `StepperMotorHolding(0x200010)`, `StepperRelativeMoveE(41000, 109000)`, holding 0 | EXMOTORDONE |
| 4 | FILARESET | holding 0x200010, `StepperRelativeMoveE(-9100, 109000)`, holding 0 | 0x200040ac |

Fan-lock watchdog 0x1d093c: reads `gp_Lock_NozzleFan[i]` and `gp_Lock_CoolingFan[i]`. A fan read as locked (1) for more than 2 checks, with the SP-mode flags clear (`sindoh_Constraints[0xa28]` / `[0xa2c]`, `CONF_ENGINE_SPMODE.ifNotUseNozzleFan` / `ifNotUseCoolingFan`), gives: fan off, that heater off, state 6, message to PrintMgr.

### Mode 8 LEVELING 2 (0x1c7c9c) — level sensor distance measurement

Start: `Upc_IO_ec_off`, `StepperHomeZLongJump`, `StepperHomeZFindHome` (**this homes Z**). On each 1 s timeout: `machine_status[0x8c] & 0x1000000` clear -> "Levelsensor Pressed" -> CANNOT_MOVE; set -> READY_TO_MOVE (sent on change only).

- 923 p1 = 3 DISTANCE_START: five times `StepperHomeZLongJump`, `StepperHomeZFindHome`, `StepperLevelJig` (0x16c95c: `engine_setZStatus(1)`, FM command 37 with an all-zero block, returns a pulse count). A negative result ends the series ("JIG Error...", sum forced to 128000). Then Z home again.
  - Result = (sum - max - min) / 3 pulses x 1000 / 2560 + `sindoh_Constraints[0xa50]`, in micrometers.
  - **Limits: < 2000 -> ERR1, > 4500 -> ERR2, else OK**; sent as type 924 with the value.
- p1 = 5: `sindoh_Constraints[0xa50]` = p2 and **database write** `CONF_ENGINE_JIGPARAM.JIG_PARAM1` (0x1c8394).
- p1 = 6: sends the compensation value back (0x200040ad).

Console `leveljig` (0x190d38): the same Z home + `StepperLevelJig` once, prints "JIG result: %fmm (%dPulse)".

### Mode 11 NOZZLE_WRITE (0x1c62cc)

Waits for message 928. p1 = 1: `nozzleDataInit(0, ..., p2)` (0x1848ac: I2C address 80, **writes 17 and 9 bytes to the nozzle EEPROM**), then `nozzleDataCheck`. p1 = 2: `nozzleDataCheck` only (0x184b60, read and compare material / diameter). Answers type 929 with 0x200040d0..d5.

### Mode 9 FTMODE (0x1c8914) — serial command interpreter on /dev/ttyUSB0

Port: 115200 baud, raw. A line ends with LF, CR ignored, 1024-byte buffer. Commands are matched case-insensitively by prefix; answers are text (`$OK$`, `$NG$`, ...).

`ftStatus` (0x3e0238): 0 INIT, 1 IDLE, 3 sensor wait. States 2 and 4 have handlers but nothing ever sets them, so `&uistop&`, the `$CHECKEDM$ X/Y/Z/E` motor polling and `$TOUCHED$` are dead code in both programs. In INIT the loop sends `$PING$` every 100 passes (10 ms each).

**INIT state**
- `&response&`: for each of 42 pad names except D30 and E0, runs `/app/register.sh --setconf <pad> 0` (a `devmem` write of the pad configuration, not persistent). Then `ftStatus = 1`, answer `$READY$`.
- Pad table at 0x2c71dc: A14 A15 C9 C17 C20 C21 D1 D7 D8 D10 D12 D13 D16 D18 D30 E0 E20 E29 E31 F0 F1 F7 F14 F15 F17 F20 F23 F25 F28 F31 G0 G10 G17 G18 G19 G21 G23 G24 G25 G26 H0 H1.

**IDLE state**

| Command | What it does | Pass |
|---|---|---|
| `&ramsize&` | `sysconf` pages x page size | > 1,000,000,000 |
| `&sendmac&` | `fw_printenv ethaddr_sdh -n`, sends the text | `$NG$` on failure |
| `&setmac& <mac>` | **`/app/karas_pinetree_util.sh --set-mac <mac>`** (script: `fw_setenv ethaddr_sdh` on mmcblk0boot1), `ifconfig eth0 hw ether`, reads back | first 17 chars equal |
| `&motordriver&` | motors 0..7: `UART_motorSelect(i)`, `tmc2224_getRegister(2)` | reply byte [6] > 1 for all |
| `&motordriver1x&` | same, skips motors 0, 4, 6 (checks X2 1, Y 2, Z 3, E2 5, C2 7) | same |
| `&motorinit&` | clears the 25-byte motor-run record | always `$OK$` |
| `&x1motor&` `&x2motor&` `&y1motor&` `&z1motor&` `&c1motor&` `&c2motor&` `&e1motor&` `&e2motor&` | `FT_motorFindHome(mask)` 0x16cdf0: **FM command 64**, block[0x2a0] = mask; masks 1, 0x100, 2, 4, 0x100000, 0x200000, 8, 0x10 | result byte [0..7] (X1 X2 Y Z C1 C2 E1 E2, status offset 0xb4..0xbb) == 1 |
| `&motorrun2x&` | `FT_Rotate(0x30011f)` 0x16cb1c: **FM command 63**, block[0x2a0] = mask; saves 14 "home touch" counts (status 0xb4..0xc1). Refused (`$NG$`) if a motor run was already done | first 8 counts all nonzero |
| `&motorrun1x&` | `FT_Rotate(0x200116)` (X2, Y, Z, E2, C2) | counts X2, Y, Z, C2, E2 nonzero |
| `&x1home&` `&x2home&` `&y1home&` `&z1home&` `&c1home&` `&c2home&` `&e1home&` `&e2home&` `&pr1home&` `&pr2home&` `&fencoder1&` `&fencoder2&` `&rencoder1&` `&rencoder2&` | no motion; looks at the saved count of that input ("MOTORRUN_(1/2)X command first!" if none) | **count > 17** |
| `&autolevel&` | `gp_En_LevelSensor` (E25) = 1, opens F25 output = 0, opens C17 input, up to 4 reads 1 s apart | C17 reads 0 |
| `&wifi&` | reads 17 bytes of `/sys/class/net/mlan0/address` | readable |
| `&camera&` / `&cameracheck&` | opens `/dev/video0` | opens |
| `&playback&` | opens `/dev/snd/by-id/usb-Conexant_CONEXANT_USB_AUDIO_000000000000-00` | opens |
| `&usbhost&` | the three above together | the audio open decides |
| `&ethercheck&` | `cp -f /etc/network/interfaces_backup /etc/network/interfaces ; sync` (**overwrites the network config**), `ifdown eth0`, `ifup eth0`, pings the eth0 gateway | ping answers |
| `&heaterbd1&` | G10 input must read 0; C9 output = 1 -> A14 input must read 1; C9 = 0 -> A14 must read 0 | both steps |
| `&heaterbd2&` | G11 input must read 0; C9 = 1 -> A15 = 1; C9 = 0 -> A15 = 0 | both |
| `&heaterex1&` | D10 output 1 -> D1 input 1; D10 0 -> D1 0 | both |
| `&heaterex2&` | G26 output 1 -> G17 input 1; G26 0 -> G17 0 | both |
| `&thermibd1&` | `machine_status[0x38]` / 1000 | 20.0 .. 30.0 |
| `&thermirex1&` / `&thermirex2&` | `machine_status[0x4c]` / `[0x50]` / 1000 | 1.965 .. 1.985 (unit not readable) |
| `&ledlamp&` | D12 output 0 -> D8 input 0; D12 1 -> D8 1 | both |
| `&ampshtdn&` | F20 output 0 -> E29 input 0; 1 -> 1 | both |
| `&clutchrev1&` | F14 output -> F7 input, 0 then 1 | both |
| `&clutchrev2&` | F17 output -> E31 input | both |
| `&pressurerel1&` | F31 output -> G0 input | both |
| `&pressurerel2&` | E20 output -> C21 input | both |
| `&solenoid1&` | D13 output -> C20 input | both |
| `&solenoid2&` | G19 output -> F0 input | both |
| `&fannz1&` | `gp_En_NozzleFan[1]` (F28) = 1; up to 3 tries 1 s apart reading `gp_Lock_NozzleFan[1]` (H0) | lock reads 0 |
| `&fannz2&` | `gp_En_NozzleFan[0]` (H1) = 1; `gp_Lock_NozzleFan[0]` (G24) | lock 0 |
| `&fancl1&` | opens G23 output = 1; `gp_Lock_CoolingFan[0]` (G25) | lock 0 |
| `&fancl2&` | opens D7 output = 1; `gp_Lock_CoolingFan[1]` (F1) | lock 0 |
| `&fanpsu&` | opens F23 output = 1; `gp_Lock_PSUFan[0]` (G18) | lock 0 |
| `&fanmain1&` | opens G21 output = 1; `gp_Lock_MainFan[0]` (F15) | lock 0 |
| `&fanmain2&` | `gp_En_MainFan[1]` = 1; `gp_Lock_MainFan[1]` (error texts name D30 / E0). Prints "test ok" in both branches but answers `$NG$` on failure | lock 0 |
| `&fanmain21x&` | same two globals (error texts name D16 / D18) | lock 0 |
| `&smartic1&` / `&smartic2&` | `engine_initCallsmartIC(0 / 1)` 0x1b7418 (`init_smart_ic`, `getCartInfo`) | chip found |
| `&uitouch&` | `FT_UI_KEY_PRESSED = -1`, waits up to 5 s; `GoPrintResult` (0x1eeae0) sets it to 0 on a UI event while `ftStatus == 1` | changed within 5 s |
| `&snapshotver&` | runs **`/snapshot_version.sh -v`** and sends its output (`$NOTFOUND$` if the file is missing) | output 2..30 chars |
| `&wificheck&` | opens `/mnt/sda1/wifi.txt` | opens |
| `&heateron&` | **`mech_build_plate_fullOn(0)` (target 150) and `mech_extruder_fullOn(0)` (target 280)**, answers `$START$`. Nothing in the FT code switches them off again | - |
| `&sensorfl&` | answers `$WAITS$`, `ftStatus = 3` | - |

**Sensor state (3).** `&stopfl&` answers `$INTERRUPTEDS$ F` and `$INTERRUPTEDS$ L` for the bits (0x100, 0x200) not yet seen and returns to IDLE. The polling would answer `$CHECKEDS$ F` / `$CHECKEDS$ L`, but the mask it tests is only refreshed in the dead state 2, so as read it never fires.

None of the fan, clutch, solenoid, pressure-release, LED or amplifier tests writes the output back. Handles opened in the test are closed; the ones in globals stay at 1.

### Console test commands
- `ftgohome <X1|X2|Y1|Z1|C1|C2|E1|E2>` (0x194204): `FT_motorFindHome`, prints the 8 results.
- `ftm <X1..E2|1X|2X>` (0x194578): `FT_Rotate`, prints the 14 counts.
- `setjigsolenoid <on s> <off s>` (0x1884e4): forever `StepperSolenoidOn(1)` (FM command 42) / `StepperSolenoidOff(1)`.
- `testmove` (0x18ef28): `upc_sendTestMove`.

## Names and lines

**Motor masks** for FM commands 63 / 64 (block word 0x2a0): X1 0x1, Y 0x2, Z 0x4, E1 0x8, E2 0x10, X2 0x100, C1 0x100000, C2 0x200000. The 2X set is 0x30011f, the 1X set 0x200116 (X2, Y, Z, E2, C2). Driver UART numbers X1 0, X2 1, Y 2, Z 3, E1 4, E2 5, C1 6, C2 7 are confirmed by the string at 0x26f7d4.

**Count order of `FT_Rotate`**: X1, X2, Y, Z, C1, C2, E1 (EX1), E2 (EX2), PR1, PR2, FE1, FE2, RE1, RE2 — home sensors, pressure-release home, front and rear filament encoders.

**FT test lines** (pad = GPIO number, direction as the test uses it):

| Name in the test | Output | Input (feedback) |
|---|---|---|
| Auto level sensor | E25 = 153 enable (`gp_En_LevelSensor`), F25 = 185 driven 0 | C17 = 81 |
| Bed heater 1 | C9 = 73 | A14 = 14; G10 = 202 must be 0 first |
| Bed heater 2 | C9 = 73 | A15 = 15; G11 = 203 must be 0 first |
| Extruder heater 1 | D10 = 106 | D1 = 97 |
| Extruder heater 2 | G26 = 218 | G17 = 209 |
| LED lamp | D12 = 108 | D8 = 104 |
| Amplifier shutdown | F20 = 180 | E29 = 157 |
| Clutch rev 1 | F14 = 174 | F7 = 167 |
| Clutch rev 2 | F17 = 177 | E31 = 159 |
| Pressure release 1 | F31 = 191 | G0 = 192 |
| Pressure release 2 | E20 = 148 | C21 = 85 |
| Solenoid 1 | D13 = 109 | C20 = 84 |
| Solenoid 2 | G19 = 211 | F0 = 160 |
| Nozzle fan 1 | F28 = 188 (`gp_En_NozzleFan[1]`) | H0 = 224 lock (`gp_Lock_NozzleFan[1]`) |
| Nozzle fan 2 | H1 = 225 (`gp_En_NozzleFan[0]`) | G24 = 216 lock (`gp_Lock_NozzleFan[0]`) |
| Cooling fan 1 | G23 = 215 | G25 = 217 lock (`gp_Lock_CoolingFan[0]`) |
| Cooling fan 2 | D7 = 103 | F1 = 161 lock (`gp_Lock_CoolingFan[1]`) |
| PSU (input) fan | F23 = 183 | G18 = 210 lock (`gp_Lock_PSUFan[0]`) |
| Main fan 1 | G21 = 213 | F15 = 175 lock (`gp_Lock_MainFan[0]`) |
| Main fan 2 (1X board) | D16 = 112 (`gp_En_MainFan[1]`) | D18 = 114 lock (`gp_Lock_MainFan[1]`) |

The "input" pads in the feedback column are jig loop-back lines. On a normal printer several of them are outputs or other functions, which is why `&response&` first reconfigures 40 pads as GPIO.

**Other lines opened in `engine_initGPIO` 0x1d3dd8 (1X):**
- `gp_En_PSUFan[1]` D31 = 127 out; `gp_Lock_PSUFan[1]` E1 = 129 in.
- `gp_cartFilaSensor[1]` C16 = 80, `[0]` C12 = 76; `gp_extrFilaSensor[1]` D24 = 120, `[0]` D25 = 121.
- `gp_testPin` D11 = 107 out — opened, no other reference found.
- `gp_motor_select_0/1/2` E18 = 146, E19 = 147, E21 = 149; `gp_motor_decoder` E24 = 152.
- `gp_Lock_CntlFan` C31 = 95 in; `gp_Nozzle_Voltage_On` C5 = 69 out.

**Fan numbers of `mech_fan_control_config(n, duty)` 0x183b18**, as far as the code names them: 0 and 1 nozzle fans, 4 and 5 cooling fans, 13 the "cntl" fan. 2, 3, 6, 7, 10 print "not existed in PRIME". 8, 9, 11, 12 are used but not named in what was read.

## testParam, UpcSetTestParam, ENGINE_showtestparam, upc_sendTestMove

- `testParam` (0x3df3e8, 224 B): 32 chars (offset 0), 16 shorts (0x20), 8 ints (0x40), 8 int64 (0x60), 8 doubles (0xa0). The layout comes from `ENGINE_showtestparam` 0x191470, which only prints it and ends with "NOTE: D 1 -> autoleveling final threshold".
- `UpcSetTestParam` 0x1742d4: opens `/dev/upc0`, ioctl 0xc0047524 with offset 45080 ("Write command to DTCM, offset 45080"), writes the 224 bytes. The block is copied into the motion core's shared memory.
- Callers: `engine_thread` 0x1ae814 sets double[0] = 0.1, then shows and sends it at every start (0x1ae82c). Console `settestparam <C|S|I|L|D> <index> <value>` 0x1917c4 stores one field, then shows and sends. `showtestparam` 0x191444 only shows.
- `upc_sendTestMove` 0x16f3f0: FM command 18 with an all-zero 76-byte block; its only caller is `testmove`.

## Jig count

Table `RECORD_ENGINE_JIG_COUNT (NO, JIG_NUMBER, EXECUTED_NUMBER)`.
- `db_inc_jigCount_byOne(n)` 0x166a60: `insert or replace ... values (n, n, COALESCE(old EXECUTED_NUMBER, 0) + 1)`. Called once per completed cycle with n = 1, 2, 3, 4, 5, 10, 12 (the cycle modes under "Cycle modes"). A database error asserts ("DBEr == OK").
- `db_get_jigCount(n, &out)` 0x166c30: printed as " #%d done" after each cycle and by `jigshow` for 1..12.
- `db_del_jigCount(n)` 0x166b50: `delete ... where NO = n`, from `jigreset` for the current jigMode.

## Persistent writes

| What | Where | When |
|---|---|---|
| Database `CONF_ENGINE_GENERAL.jigMode` | `jigset` 0x18f940 | console command; the printer then starts in that mode at every boot until `jigset 0` |
| Database `RECORD_ENGINE_JIG_COUNT` | `db_inc_jigCount_byOne` | every cycle of modes 1, 2, 3, 4, 5, 10, 12 (one write per cycle, endless) |
| Database `CONF_ENGINE_JIGPARAM.JIG_PARAM1` | 0x1c8394 | LEVELING 2, UI request 12 |
| **U-Boot environment `ethaddr_sdh`** (mmcblk0boot1) | `&setmac&` 0x1c91dc | FT command |
| `/etc/network/interfaces` overwritten from the backup | `&ethercheck&` 0x1cb8e0 | FT command |
| **Nozzle EEPROM** (I2C 0x50) | `nozzleDataInit` 0x1848ac | NOZZLE_WRITE mode, message 928 p1 = 1 |
| `/snapshot_version.sh -v` is executed | `&snapshotver&` 0x1cfb4c | FT command; run by hand without arguments that script rewrites boot settings; what `-v` does is not read |
| Pad configuration registers (`devmem`) | `&response&` | not persistent, but re-muxes 40 pads until reboot |

Not found in the test code: any fuse write, any NAND/mtd write, any cartridge chip write. `&smartic1/2&` call `init_smart_ic` and `getCartInfo`; The inside of `init_smart_ic` is not read.

Heat and motion hazards rather than persistence: `&heateron&` (bed and nozzle full on, no off), mode 6 (220), mode 10 (80), LEVELING 1 (200), LEVELING 2 and `leveljig` (Z home).

## 2X differences

- **Same in both**: structure, FT command list, GPIO pads and arguments in every FT test, FM commands (63, 64 with block[0x2a0]; 23, 24, 37, 18), masks, and limits (17 touches, 2000..4500 um, thermistor windows).
- **2X addresses**: `engine_doJigJob` 0x1bd8b4, `FT_Rotate` 0x171324, `FT_motorFindHome` 0x1715f8, `StepperLevelJig` 0x171164, `Stepper_jigmovexyhome` 0x1764e8, `jigset` 0x187810, `JIGModeReqService` 0x1fb124, `JIGModeResultService` 0x1f47dc, `UpcSetTestParam` 0x179300, `ENGINE_showtestparam` 0x189418, `upc_sendTestMove` 0x17403c, `testParam` 0x3e7bf0, `engine_initGPIO` 0x1d95ac. jigMode field `[0xeb0]`, compensation field `[0xf14]`.
- **Two more modes**; `jigset` accepts 0..14, `jigshow` lists 1..14.
  - 13 YMOVE_YCKO (0x1be36c): holding 259, `engine_initGoX1X2`, holding 2, Y to 241, then 15597 / 241, prints "Y Move Count". **No jig count write.**
  - 14 RHEA Extruder (0x1beb14): heaters and bed off, fans 13 and 12 at 100, then message 923: p1 0 / 9 = heater 1 / 2 to **270**, 1 / 10 = off (20), 2 = `StepperMotorMoveInfi(1, 0, 20005)` and `(256, 1, 20005)` (both X motors run endlessly), 3 = stop.
- **Small move changes**: YMOVE_KSLEE and the bushing move test `ifNewYfact` (0x4ad234) and pass a second argument to `StepperAbsoluteMoveY`; XMove for Prime uses X2 = 18240 instead of 18600.
- **UI control codes are shifted by one from 3 up.** EXMOTOR_OFF = 3 is new (`JIGModeReqService`: request 5 with parameter 0 sends 3, else 2). Then DISTANCE_START 4, FILARESET 5, save compensation 6, send compensation 7, HEATER01 COOLDOWN 8, HEATER02 ON 9, HEATER02 OFF 10, HEATER02 COOLDOWN 11, HEATER01 CHANGE 12, HEATER02 CHANGE 13. Result codes (0x200040xx) and `JIGModeResultService` are identical.
- **`&response&` depends on the board revision.** It calls `engine_checkBoardRevision` (0x1d6348): `/sys/kernel/board_name` starting "Prime_r2" -> 1 (eMMC board); file missing -> 0 (NAND board). Revision 1 skips pads D30 and E0; revision 0 skips D16 and D18; another value prints "unknown board type" (not followed further).
- **`engine_initGPIO` has two sets**, chosen by `machine_Constraints[4]`:
  - when 0: extruder filament sensors E6 = 134 / E7 = 135, `gp_En_MainFan[1]` D30 = 126, `gp_En_PSUFan[1]` D31 = 127, `gp_Lock_MainFan[1]` E0 = 128, `gp_Lock_PSUFan[1]` E1 = 129;
  - otherwise: D24 / D25, D16 = 112, D17 = 113, D18 = 114, D19 = 115.
  - So `&fanmain2&` (texts D30 / E0) fits the first set and `&fanmain21x&` (texts D16 / D18) the second; both commands use the same two globals. The remaining lines equal the 1X list.

## Not read or unsure

- What FM commands 23, 24, 37 and 18 make the motors do (distances, speeds). Only the command number and its fields are host side.
- Commands 63 and 64 on a machine; the extruder inputs of command 64 on the 2X's other board revision; what a stepper block does with a second start in the same pass (both extruders or both feed motors selected).
- Units of the speed arguments and of the thermistor window 1.965..1.985.
- The meaning of the 70 limit in XMove for Prime.
- Names of fans 8, 9, 11, 12; purpose of `gp_testPin` (D11).
- JobMgr's handling of messages 400/57 and 927, and where the UI builds message 0x601 (the screen app side).
- `tmc2224_getRegister(2)` reply layout (only "byte 6 > 1" is read).
- Inside `init_smart_ic`, `/snapshot_version.sh -v`, and `engine_emergencyStopProcess`.
- Whether the test's pads match the real 2X NAND (Prime_r1) board: the code is the same as the 1X; only the D30/E0 versus D16/D18 choice is revision dependent.
- Whether a DP200 family or 7X program has the same test: not looked at.
