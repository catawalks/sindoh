# Open filament on a DP201 / DP202

USB stick files that switch on Sindoh's own open-filament mode ("Open
Material") on a **DP201** or **DP202** that runs the stock firmware
**RODIN_200730_2**, and a second file that undoes it.

> **Status: not run on a real DP201 yet.** Both scripts were read
> against Sindoh's firmware and tested on a PC against a copy of a stock
> settings database, with stand-ins for Sindoh's tools. If you run them,
> please tell us how it went.

Sindoh's own open-filament file (`unmistakable_tliQSet.she`, from the
RODIN_191210_1 update) does nothing on a DP201: its list holds DP200
model IDs only. And a Q on the model ID is not enough on a DP201; see
[What the firmware needs](#what-the-firmware-needs).

## Which printers

| Model ID now | Result |
|---|---|
| `3DP201`, `3DP201A`, `3DP201CM`, `3DP202` | gets a `Q` and the two switches below |
| `3DP201Q`, `3DP201AQ`, `3DP201CMQ`, `3DP202Q` | keeps its ID, gets the two switches |
| `3DP201K`, `3DP201J`, `3DP201C` (and their `Q` forms), `3DP203KQ` | left alone: the touch screen has no open-filament button for these IDs |
| anything else (DP200, Model 1, ...) | left alone |

The printer shows its model ID on the first screen of the script, before
anything is changed.

## How to use it

1. Update the printer to **RODIN_200730_2** first (the script stops on an
   older firmware).
2. **Unload the filament** and take the cartridge's filament out of the
   printer.
3. Format a USB stick as FAT32 and create the folder `_update_rodin` on
   it.
4. Put **only** `unmistakable_DP201_OpenFilament.she` in that folder. The
   printer runs every `unmistakable*.she` it finds there, so no other
   file of that kind, and no Sindoh `update.she`.
5. Plug the stick into the printer while it is on and idle:
   - it shows the current model ID; touch to continue
   - it shows the new ID and "cloud off"; touch to do it
   - pull the stick at either prompt to cancel: nothing is changed, and the
     printer restarts
   - at "Done", pull the stick: the printer reboots
6. On the printer: **Settings → OPEN MATERIAL**, and switch it on there.
   The printer asks for the material and nozzle temperature at each load.

**Do not switch the printer off while the screen says "DO NOT POWER
OFF"** (a few seconds): Sindoh's own command for changing the ID also
writes the boot loader's settings (see below).

The script saves a small text file next to itself on the stick,
`dp201_open_filament_before_XXXXXXXX.txt`, with the model ID and the four
settings as they were (the X's are a checksum of the printer's serial
number, so one stick can serve several printers). Keep that stick, or
that file, for the way back.

## The way back

Unload the filament, then run `unmistakable_DP201_OpenFilamentRevert.she`
the same way (alone in `_update_rodin`). It takes the `Q` off, switches
open-filament mode and its service switch off, and, when this printer's
`dp201_open_filament_before_XXXXXXXX.txt` is in the same folder, puts
the model ID and the cloud settings back exactly as that file says.
Without the file the cloud settings stay off.

Do not run the revert file on a printer that left the factory with a `Q`
ID unless you have the saved file: it would take that printer's `Q` away.

## What it changes

In the printer's settings database, `/app/nvram/karas.db`:

- the model ID, with Sindoh's own `karas_pinetree_util.sh --set-tli`
  (skipped when the ID already has its `Q`). As on any ID change, that
  command does more: it sets the default time zone for the ID's region,
  the vendor, model and user names and the home page, **rewrites the boot
  logo and a few boot loader settings** (`fw_setenv`: the progress bar
  and the kernel's start line, to the values Sindoh uses), and copies the
  database to `/backup`. Sindoh's own Q script runs the same command.
- `CONF_ENGINE_SPMODE.openCartridge = 1` (row 4): the service switch
  that lets the settings page show the button.
- `CONF_SETTING.Cloud_Setting = 0` and `CONF_ENGINE_SPMODE.cloudOnOff =
  0` (row 4): Sindoh's cloud printing off.
- `CONF_ENGINE_SPMODE.openCartridgeSupport = 0` (row 4), only when it
  holds something other than 0 or 1 (see the 2017 firmware below). This
  is the open-filament setting itself; the script never switches it on,
  only the printer's own OPEN MATERIAL page does.

The firmware's program files are not touched.

## What the firmware needs

Read from RODIN_200730_2 (the touch screen's pages and the motion
program; details in [docs/dp200_family_models.md](../docs/dp200_family_models.md)):

- The **motion program** has no model check for open filament. It reads
  one setting at start, `openCartridgeSupport`, and runs in
  open-cartridge mode when that is 1, on a DP200 and a DP201 alike.
- The **touch screen** decides who may switch that setting on. Its
  "OPEN MATERIAL" button is shown on a DP201 only when all three hold:
  the model ID is `3DP201Q`, `3DP201AQ`, `3DP201CMQ` or `3DP202Q`; the
  service switch `openCartridge` is 1; and the cloud setting is off.
  With the cloud on, the button is shown for DP200 IDs only.
- The service page that sets `openCartridge` offers that switch for
  DP200 IDs only, so on a DP201 it can only be set in the database.

The service switch is needed on a DP200 too. The history left in one
DP200's memory shows it: with the `Q` set and RODIN_200730_2 installed
the switch was still 0, and it was turned on in a separate step
afterwards (on a DP200 the hidden service menu, SP MODE → SETTINGS VALUE
CHANGE → OPEN MATERIAL, does that). Setting it does no harm: only the
touch screen reads it.

**If the printer ever ran the 2017 "_open" firmware with open filament
on:** that firmware stored "on" as the number 404232216, and
RODIN_200730_2 only knows 0 and 1. With the old number left in, the
printer asks for a cartridge, the screen hides the way into its service
menu, and even with the button visible the OPEN MATERIAL page cannot be
operated. The script therefore resets such a value to 0 (off). Read from
the firmware and tested on a PC only, like the rest.

Not read: what the DP201's load and unload routines do differently in
open-filament mode. Sindoh's instructions for the DP200 say to tape up
the cartridge lever; expect the same here.

## Files

| File | |
|---|---|
| `unmistakable_DP201_OpenFilament.she` | the file for the stick |
| `unmistakable_DP201_OpenFilamentRevert.she` | the way back |
| `*.sh` | their sources; packed with `install/usb/pack_she.sh` of [sindoh-klipper](https://github.com/catawalks/sindoh-klipper) |
