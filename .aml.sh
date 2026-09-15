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
PARTITIONS="/system /vendor /odm /system_ext"

#ui_print() { :; } # Do not need to actually print during aml
abort() { :; } # Keep going

# MMT-Ex needed stuff
INFO=$mod/.$MODID-files

. "$mod"/files/nauglamir.sh

# AML reruns this every boot, after metamount.sh already ran once - every
# edit above is a temp-file+rename, which orphans whatever rule pointed at
# the old inode. Re-point it at the fresh file, same as AML's own service.sh.
if $NOMOUNT; then
  NM=/data/adb/modules/nomount/bin/nm
  N=0
  for i in $(find "$MODPATH/system" "$MODPATH/vendor" "$MODPATH/system_ext" "$MODPATH/odm" -type f 2>/dev/null); do
    j="$(echo "$i" | sed -e "s|$MODPATH||" -e 's|/system/odm|/odm|' -e 's|/system/vendor|/vendor|' -e 's|/system/system_ext|/system_ext|')"
    rj="$(realpath "$j" 2>/dev/null)"
    if [ -n "$rj" ] && [ -f "$rj" ]; then
      "$NM" del "$rj" 2>/dev/null || true
      "$NM" add "$rj" "$i" && N=$((N + 1))
    fi
  done
  [ "$N" -gt 0 ] && log -p i -t "AINUR SILMARIL" "re-injected $N file(s) via NoMount"
fi

cp -f "$VALI"/silmaril_aml_install_log.txt /data/media/0/silmaril_aml_install_log.txt

MODPATH=$AMLMODPATH