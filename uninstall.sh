# Don't modify anything after this
if [ -f "$MODDIR/persist.prop" ]; then
  awk -F= '/^[a-zA-Z0-9_.-]+=/{print $1}' "$MODDIR/persist.prop" | while read -r prop; do
    resetprop -p --delete "$prop" >/dev/null 2>&1
  done
fi
rm -f /data/media/0/silmaril_debug.zip 2>/dev/null; rm -f /storage/emulated/0/silmaril_debug.zip 2>/dev/null
if [ -f "$INFO" ]; then
  while read -r LINE; do
    if [ "$(echo -n "$LINE" | tail -c 1)" == "~" ]; then
      continue
    elif [ -f "$LINE~" ]; then
      mv -f "$LINE~" "$LINE"
    else
      rm -f "$LINE"
      while true; do
        LINE=$(dirname "$LINE")
        if [ "$(ls -A "$LINE" 2>/dev/null)" ]; then
          break 1
        else
          rm -rf "$LINE"
        fi
      done
    fi
  done < "$INFO"
  rm -f "$INFO"
fi