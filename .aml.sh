#!/system/bin/sh
AMLMODPATH=$MODPATH
MODPATH=$mod
AML=true
VALI=$mod/files/valinor
set -x; exec 2> >(tee -a "$VALI/silmaril_aml_install_log.txt" >&2)

alias sed="$VALI/tools/arm64/sed"
alias tinymix="$VALI/tools/arm64/tinymix"
alias xmlstarlet="$VALI/tools/arm64/xmlstarlet"

MODID=<MODID>
MOUNT_MODE=""
PARTITIONS="/system /vendor /odm /system_ext"

#ui_print() { :; } # Do not need to actually print during aml
abort() { :; } # Keep going

# MMT-Ex needed stuff
INFO=$mod/.$MODID-files

find_raw_block() {
  local part="$1"; local p_name="${part#/}"; local dev="$(df "/$p_name" 2>/dev/null | tail -n1 | awk '{print $1}')"; [ -L "$dev" ] && dev="$(readlink -f "$dev")"; [ -b "$dev" ] && echo "$dev" && return 0
  for b in "/dev/block/mapper/$p_name" "/dev/block/mapper/${p_name}_a" "/dev/block/mapper/${p_name}_b"; do
    [ -b "$b" ] && echo "$b" && return 0
  done
  local slot="$(getprop ro.boot.slot_suffix 2>/dev/null)"
  for b in "/dev/block/by-name/$p_name" "/dev/block/by-name/${p_name}${slot}"; do
    [ -b "$b" ] && readlink -f "$b" && return 0
  done
  return 1
}

mount_mirrors() {
  $KSU && mount -o rw,remount "$MAGISKTMP" 2>/dev/null; mkdir -p "$ORIGDIR"/system; local sys_dev="$(find_raw_block system)"
  if [ -n "$sys_dev" ] && mount -o ro "$sys_dev" "$ORIGDIR"/system 2>/dev/null; then
    :
  else
    if $SYSTEM_ROOT; then
      mkdir -p "$ORIGDIR"/system_root; mount -o ro / "$ORIGDIR"/system_root 2>/dev/null; mount -o bind "$ORIGDIR"/system_root/system "$ORIGDIR"/system 2>/dev/null
    else
      mount -o ro /system "$ORIGDIR"/system 2>/dev/null
    fi
  fi
  for i in /vendor $PARTITIONS; do
    [ -d "$i" ] || continue; [ -d "$ORIGDIR$i" ] && continue; mkdir -p "$ORIGDIR$i"; local part_dev="$(find_raw_block "$i")"
    if [ -n "$part_dev" ] && mount -o ro "$part_dev" "$ORIGDIR$i" 2>/dev/null; then
      continue
    fi
    mount -o ro "$i" "$ORIGDIR$i" 2>/dev/null
  done
}

. "$mod"/files/nauglamir.sh

[ "$MOUNT_MODE" = "NOMOUNT" ] && {
  NM="/data/adb/modules/nomount/bin/nm"
  if [ -x "$NM" ]; then
    DIRS=""
    for d in "$MODPATH/system" "$MODPATH/vendor" "$MODPATH/system_ext" "$MODPATH/product" "$MODPATH/odm"; do
      [ -d "$d" ] && DIRS="$DIRS $d"
    done
    [ -n "$DIRS" ] && find $DIRS -type f -print0 2>/dev/null | {
      N=0
      while IFS= read -r -d '' MOD_FILE; do
        TARGET_PATH="${MOD_FILE#$MODPATH}"; REAL_TARGET="$(realpath "$TARGET_PATH" 2>/dev/null)"; [ -n "$REAL_TARGET" ] && TARGET_PATH="$REAL_TARGET"; [ -f "$TARGET_PATH" ] || continue; "$NM" del "$TARGET_PATH" 2>/dev/null || true; "$NM" add "$TARGET_PATH" "$MOD_FILE" && N=$((N + 1))
      done
      [ "$N" -gt 0 ] && log -p i -t "AINUR SILMARIL" "re-injected $N file(s) via NoMount"
    }
  fi
}

cp -f "$VALI"/silmaril_aml_install_log.txt /data/media/0/silmaril_aml_install_log.txt

MODPATH=$AMLMODPATH