#!/bin/sh
# Undo unmistakable_DP201_OpenFilament on a Sindoh DP201 / DP202: the
# model ID loses its Q (3DP201Q -> 3DP201, 3DP201AQ -> 3DP201A,
# 3DP201CMQ -> 3DP201CM, 3DP202Q -> 3DP202), open-filament mode and its
# service switch go off (openCartridgeSupport = 0, openCartridge = 0).
#
# With dp201_open_filament_before.txt on the stick (the file the other
# script saved next to itself), the model ID, the service switch and the
# cloud settings go back to exactly what that file says. Without it the
# cloud settings stay as they are.
#
# UNLOAD THE FILAMENT FIRST: the printer comes back in cartridge mode.
#
# Safety: only acts on the four Q IDs above; only a real touch confirms;
# pulling the USB stick cancels. A printer that left the factory with a
# Q ID has the same ID: the screen says this is only for a printer the
# other script changed.
#
# Run by the stock /app/auto_update.sh from _update_rodin/ on a USB stick.
exec >/dev/console 2>&1
DB=${DB:-/app/nvram/karas.db}
UTIL=${UTIL:-/app/karas_pinetree_util.sh}   # (DB=, UTIL=, NO_REBOOT=1: testing)
STICK=${1:-/mnt/sda1/_update_rodin}
ME=`ls "$STICK"/unmistakable_DP201_OpenFilamentRevert.she 2>/dev/null | head -1`
[ -n "$ME" ] || ME=$STICK/unmistakable_DP201_OpenFilamentRevert.she
BEFORE=$STICK/dp201_open_filament_before.txt

show() { /app/display.sh '<font color="#0040b0">== DP201 OPEN OFF ==</font>' "$1" "$2" "$3"; echo "[dp201-open-revert] $1 $2 $3"; }
confirm() {
    while :; do
        /app/tinydebug keywait
        rc=$?
        sleep 1
        [ -f "$ME" ] || { echo "[dp201-open-revert] stick removed: cancelled"; exit 1; }
        [ $rc = 0 ] && return 0
        show "$@"
    done
}
leave() {
    show "$@"
    while [ -f "$ME" ]; do sleep 1; done
    [ -n "$NO_REBOOT" ] || $UTIL --reboot
    exit 0
}
q() { sqlite3 $DB "$1" 2>/dev/null; }
# val NAME: the value of NAME= in the saved file, digits and ID letters only
val() { sed -n "s/^$1=\([0-9A-Za-z]*\).*/\1/p" "$BEFORE" 2>/dev/null | head -n 1; }

/app/tinydebug wdt disable
kill -9 `pidof stdin2log` 2>/dev/null
kill -9 `pidof appBrowser` 2>/dev/null
/app/tinydebug wdt disable

TLI=`q "select MachineTLI from INST_MACHINE"`
case "$TLI" in
    3DP201Q|3DP201AQ|3DP201CMQ|3DP202Q) NEW_TLI=${TLI%Q} ;;
    *)  leave "Model ID: $TLI" "no DP201 Q ID: skip" "Pull stick to exit" ;;
esac
NEW_OC=0
NEW_CS=
NEW_CO=
if [ -f "$BEFORE" ]; then
    _t=`val TLI`
    case "$_t" in
        3DP201|3DP201A|3DP201CM|3DP202|3DP201Q|3DP201AQ|3DP201CMQ|3DP202Q) NEW_TLI=$_t ;;
    esac
    case "`val openCartridge`" in 1) NEW_OC=1 ;; esac
    case "`val Cloud_Setting`" in 0) NEW_CS=0 ;; 1) NEW_CS=1 ;; esac
    case "`val cloudOnOff`" in 0) NEW_CO=0 ;; 1) NEW_CO=1 ;; esac
fi

show "Model ID: $TLI" "Touch to continue" "Pull stick to cancel"
confirm "Model ID: $TLI" "Touch to continue" "Pull stick to cancel"
show "Filament unloaded?" "Only after DP201 Open" "Touch: set $NEW_TLI"
confirm "Filament unloaded?" "Only after DP201 Open" "Touch: set $NEW_TLI"

show "Setting $NEW_TLI" "open filament off" "DO NOT POWER OFF"
q "update CONF_ENGINE_SPMODE set openCartridgeSupport=0 where NO=4"
q "update CONF_ENGINE_SPMODE set openCartridge=$NEW_OC where NO=4"
[ -n "$NEW_CS" ] && q "update CONF_SETTING set Cloud_Setting=$NEW_CS where NO=4"
[ -n "$NEW_CO" ] && q "update CONF_ENGINE_SPMODE set cloudOnOff=$NEW_CO where NO=4"
# last: it also copies the database to /backup
$UTIL --set-tli $NEW_TLI
sync

TLI=`q "select MachineTLI from INST_MACHINE"`
if [ "$TLI" = "$NEW_TLI" ]; then
    show "Model ID set:" "$TLI" "Pull stick to reboot"
else
    show "Model ID NOT changed" "($TLI)" "Pull stick to reboot"
fi
/app/tinydebug keywait
[ -n "$NO_REBOOT" ] || $UTIL --reboot
exit 0
