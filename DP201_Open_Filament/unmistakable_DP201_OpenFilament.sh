#!/bin/sh
# Open filament on a Sindoh DP201 / DP202 with the stock firmware
# RODIN_200730_2.
#
# What Sindoh's firmware needs for it (read from RODIN_200730_2, see
# README.MD in this folder):
#   1. a model ID (TLI) that the touch screen lists as open-filament
#      capable: 3DP201Q, 3DP201AQ, 3DP201CMQ or 3DP202Q
#   2. the service switch CONF_ENGINE_SPMODE.openCartridge = 1
#   3. the cloud setting off (CONF_SETTING.Cloud_Setting = 0): with the
#      cloud on, the screen hides the open-filament button on a DP201
# Then "Open material" appears in the printer's settings, and switching
# it on there puts the printer in open-filament mode.
#
# Sindoh's own unmistakable_tliQSet only knows the DP200 IDs and leaves
# a DP201 as it is.
#
# What this script changes, all in /app/nvram/karas.db, after two
# touches on the screen:
#   - the model ID gets a Q (3DP201 -> 3DP201Q, 3DP201A -> 3DP201AQ,
#     3DP201CM -> 3DP201CMQ, 3DP202 -> 3DP202Q), with Sindoh's own
#     karas_pinetree_util.sh --set-tli (which also sets the time zone
#     default, the boot logo and the backup copy of the database, as on
#     any ID change)
#   - openCartridge = 1, Cloud_Setting = 0, cloudOnOff = 0
#   - openCartridgeSupport (open filament on or off) is reset to 0 = off,
#     but only when it holds neither 0 nor 1: the 2017 "_open" firmware
#     stored "on" as 404232216. RODIN_200730_2 only knows 0 and 1; with
#     that value left in, it asks for a cartridge and its OPEN MATERIAL
#     page cannot be operated
# The values from before are saved on the stick
# (dp201_open_filament_before_*.txt); unmistakable_DP201_OpenFilamentRevert
# puts them back.
#
# Safety:
#   - only acts on the eight IDs above; any other printer is left alone
#   - needs the columns of RODIN_200730_2; an older firmware is left alone
#   - only a real touch confirms; pulling the USB stick cancels
#
# Run by the stock /app/auto_update.sh from _update_rodin/ on a USB stick.
exec >/dev/console 2>&1
DB=${DB:-/app/nvram/karas.db}
UTIL=${UTIL:-/app/karas_pinetree_util.sh}   # (DB=, UTIL=, NO_REBOOT=1: testing)
STICK=${1:-/mnt/sda1/_update_rodin}
ME=`ls "$STICK"/unmistakable_DP201_OpenFilament.she 2>/dev/null | head -1`
[ -n "$ME" ] || ME=$STICK/unmistakable_DP201_OpenFilament.she

show() { /app/display.sh '<font color="#0040b0">== DP201 OPEN ==</font>' "$1" "$2" "$3"; echo "[dp201-open] $1 $2 $3"; }
# Only a real touch counts (keywait exits 0). Removing the stick makes
# Sindoh's media.connect kill -9 every tinydebug, this keywait too.
confirm() {
    while :; do
        /app/tinydebug keywait
        rc=$?
        sleep 1
        # cancelled: Sindoh's screen program was stopped above and nothing
        # starts it again but a restart
        [ -f "$ME" ] || { echo "[dp201-open] stick removed: cancelled"; [ -n "$NO_REBOOT" ] || $UTIL --reboot; exit 1; }
        [ $rc = 0 ] && return 0
        show "$@"
    done
}
# nothing changed: wait for the stick to come out, then restart the screen
leave() {
    show "$@"
    while [ -f "$ME" ]; do sleep 1; done
    [ -n "$NO_REBOOT" ] || $UTIL --reboot
    exit 0
}
q() { sqlite3 $DB "$1" 2>/dev/null; }
# w SQL: a write; the database can be locked for a moment by Sindoh's programs
w() { for _i in 1 2 3 4 5; do q "$1" && return 0; sleep 1; done; return 1; }

/app/tinydebug wdt disable
kill -9 `pidof stdin2log` 2>/dev/null
kill -9 `pidof appBrowser` 2>/dev/null
/app/tinydebug wdt disable

# this printer's own record on the stick (a checksum of its serial number,
# so that a stick used on two printers keeps them apart)
ID=`q "select MachineSerialNo from INST_MACHINE" | md5sum | cut -c1-8`
BEFORE=$STICK/dp201_open_filament_before_$ID.txt

TLI=`q "select MachineTLI from INST_MACHINE"`
case "$TLI" in
    3DP201|3DP201A|3DP201CM|3DP202) NEW_TLI=${TLI}Q ;;
    3DP201Q|3DP201AQ|3DP201CMQ|3DP202Q) NEW_TLI=$TLI ;;
    3DP201K|3DP201KQ|3DP201J|3DP201JQ|3DP201C|3DP201CQ|3DP203KQ)
        leave "Model ID: $TLI" "no open filament here" "Pull stick to exit" ;;
    *)  leave "Model ID: $TLI" "not a DP201: skip" "Pull stick to exit" ;;
esac

# The firmware, read as text (never run that file: its first line writes the
# U-Boot settings). Older ones never show the button on a DP201, and the
# 2019 one has all the columns below.
FW=`sed -n 's/.*RODIN_\([0-9][0-9]*\).*/\1/p' ${SNAP:-/snapshot_version.sh} 2>/dev/null | head -n 1`
[ "${FW:-0}" -ge 200730 ] 2>/dev/null || leave "Firmware too old" "need RODIN_200730_2" "Pull stick to exit"

# the settings as they are now
OC=`q "select openCartridge from CONF_ENGINE_SPMODE where NO=4"`
OCRC=$?
CS=`q "select Cloud_Setting from CONF_SETTING where NO=4"`
CSRC=$?
CO=`q "select cloudOnOff from CONF_ENGINE_SPMODE where NO=4"`
OS=`q "select openCartridgeSupport from CONF_ENGINE_SPMODE where NO=4"`
if [ $OCRC != 0 ] || [ $CSRC != 0 ]; then
    leave "Firmware too old" "need RODIN_200730_2" "Pull stick to exit"
fi

show "Model ID: $TLI" "Touch to continue" "Pull stick to cancel"
confirm "Model ID: $TLI" "Touch to continue" "Pull stick to cancel"
show "Enable open filament" "$NEW_TLI, cloud off" "Touch: do it"
confirm "Enable open filament" "$NEW_TLI, cloud off" "Touch: do it"

show "Setting $NEW_TLI" "and open filament" "DO NOT POWER OFF"
# keep the first record: a second run must not overwrite it
if [ ! -f "$BEFORE" ]; then
    {
        echo "TLI=$TLI"
        echo "openCartridge=$OC"
        echo "Cloud_Setting=$CS"
        echo "cloudOnOff=$CO"
        echo "openCartridgeSupport=$OS"
    } > "$BEFORE"
    sync
fi
w "update CONF_ENGINE_SPMODE set openCartridge=1 where NO=4"
w "update CONF_SETTING set Cloud_Setting=0 where NO=4"
w "update CONF_ENGINE_SPMODE set cloudOnOff=0 where NO=4"
w "update CONF_ENGINE_SPMODE set openCartridgeSupport=0 where NO=4 and openCartridgeSupport not in (0,1)"
# Last, because both ways also copy the database to /backup. --set-tli
# writes the boot loader's settings too: only when the ID really changes.
if [ "$TLI" = "$NEW_TLI" ]; then
    cp $DB ${BACKUP:-/backup/karas_backup.db}
else
    $UTIL --set-tli $NEW_TLI
fi
sync

TLI=`q "select MachineTLI from INST_MACHINE"`
OC=`q "select openCartridge from CONF_ENGINE_SPMODE where NO=4"`
OS=`q "select openCartridgeSupport from CONF_ENGINE_SPMODE where NO=4"`
case "$OS" in 0|1) ;; *) OC="$OC, mode $OS" ;; esac
CS=`q "select Cloud_Setting from CONF_SETTING where NO=4"`
[ "$CS" = 0 ] || OC="$OC, cloud $CS"
if [ "$TLI" = "$NEW_TLI" ] && [ "$OC" = 1 ]; then
    show "Done: $TLI" "Next: see README" "Pull stick to reboot"
else
    show "NOT set: $TLI" "switch: $OC" "Pull stick to reboot"
fi
# pulling the stick ends the wait too
/app/tinydebug keywait
[ -n "$NO_REBOOT" ] || $UTIL --reboot
exit 0
