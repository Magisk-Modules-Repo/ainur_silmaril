
MOD=/data/adb/modules/nomount
NM=$MOD/bin/nm
NOMOUNT=false
[ ! -f "$MOD/disable" ] && [ -x "$NM" ] && "$NM" v >/dev/null 2>&1 && NOMOUNT=true

[ -f "$MODPATH/files/valinor/tools/arm64/tinymix" ] && alias tinymix="$MODPATH/files/valinor/tools/arm64/tinymix"

# route tinymix through NoMount instead of a real bind mount when available
if $NOMOUNT; then
  for TDES in /system/bin/tinymix /vendor/bin/tinymix; do
    [ -f "$TDES" ] || continue
    RTDES="$(realpath "$TDES" 2>/dev/null)"
    if [ -n "$RTDES" ] && [ -f "$RTDES" ]; then
      "$NM" del "$RTDES" 2>/dev/null || true
      "$NM" add "$RTDES" "$MODPATH/files/valinor/tools/arm64/tinymix"
    fi
  done
else
  [ -f "/system/bin/tinymix" ] && mount -o bind "$MODPATH/files/valinor/tools/arm64/tinymix" "/system/bin/tinymix"
  [ -f "/vendor/bin/tinymix" ] && mount -o bind "$MODPATH/files/valinor/tools/arm64/tinymix" "/vendor/bin/tinymix"
fi

while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 1; done
sleep 3
resetprop --file "$MODDIR/persist.prop"
resetprop --file "$MODDIR/system.prop"
sleep 25

# NoMount never creates a real mount, so "mount | grep" always reads as
# failure under it - check nm's own rule table instead.
if $NOMOUNT; then
  "$NM" rule list 2>/dev/null | grep -q "zyx_ainur_silmaril" && log -p i -t "AINUR SILMARIL" "active - routed via NoMount VFS" || log -p e -t "AINUR SILMARIL" "not routed - check NoMount rule table"
else
  mount | grep -q "zyx_ainur_silmaril" && log -p i -t "AINUR SILMARIL" "SILMARIL mounted" || log -p e -t "AINUR SILMARIL" "SILMARIL isn't mounted"
fi

AUDS=$(pidof -s audioserver 2>/dev/null)
[ -n "$AUDS" ] && [ -f "$MODPATH/system/lib64/libnorgothrond.so" ] && { grep -q "libnorgothrond" "/proc/$AUDS/maps" 2>/dev/null && log -p i -t "AINUR SILMARIL" "AINULINDALE V2 initialized"; }
sleep 30
for service in "audioserver"; do
  for pid in $(pidof "$service" 2>/dev/null); do
    renice -n -6 "$pid" 2>/dev/null
    ionice -c 1 -n 3 -p "$pid" 2>/dev/null
  done
done
(
  sleep 40
  cd /data/media/0 && {
    "$MODPATH"/files/valinor/tools/arm64/zip -u silmaril_debug.zip silmaril_useroptions
    [ -f silmaril_aml_install_log.txt ] && {
      TMP=$(mktemp -d /data/media/0/silmaril_tmp_XXXXXX)
      [ -d "$TMP" ] && {
        mkdir -p "$TMP/files/valinor"
        cp -f silmaril_aml_install_log.txt "$TMP/files/valinor/"
        (cd "$TMP" && "$MODPATH"/files/valinor/tools/arm64/zip -u /data/media/0/silmaril_debug.zip files/valinor/silmaril_aml_install_log.txt)
        [ -n "$TMP" ] && [ -d "$TMP" ] && rm -rf "$TMP"
      }
    }
  }
) &
