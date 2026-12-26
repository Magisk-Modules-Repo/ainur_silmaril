soc_sku() {
  local val   # new plat props                                 | old plat props
  for prop in ro.vendor.qti.soc_name ro.boot.product.vendor.sku ro.product.board ro.board.platform; do
    val=$(getprop $prop); [ -n "$val" ] && echo "$val" && return
  done
}
soc_plat() {
  local val
  for prop in ro.soc.model ro.vendor.qti.soc_model; do
    val=$(getprop $prop); [ -n "$val" ] && echo "$val" && return
  done
}
soc() {
  local val
  for prop in ro.soc.manufacturer ro.soc.model ro.boot.hardware; do
    val=$(getprop $prop); [ -n "$val" ] && echo "$val" && return
  done
}
cp_ch() {
  local opt BAK UBAK FOL
  opt=$(getopt -o nr -- "$@")
  BAK=true
  UBAK=true
  FOL=false
  eval set -- "$opt"
  while true; do
    case "$1" in
      -n) UBAK=false; shift;;
      -r) FOL=true; shift;;
      --) shift; break;;
      *) abort "Invalid cp_ch argument $1! Aborting!";;
    esac
  done
  local SRC DEST OFILES
  SRC="$1"
  DEST="$2"
  OFILES="$1"
  $FOL && OFILES=$(find "$SRC" -type f 2>/dev/null)
  [ -z "$3" ] && PERM=0644 || PERM=$3
  case "$DEST" in
    $TMPDIR/*|$MODULEROOT/*|$NVBASE/modules/$MODID/*) BAK=false;;
  esac
  for OFILE in ${OFILES}; do
    local FILE
    if $FOL; then
      if [ "$(basename "$SRC")" = "$(basename "$DEST")" ]; then
        FILE="${OFILE//$SRC/$DEST}"
      else
        FILE="${OFILE//|$SRC|$DEST/$(basename "$SRC")|/$DEST/$(basename "$SRC")}"
      fi
    else
      if [ -d "$DEST" ]; then
        FILE="$DEST/$(basename "$SRC")"
      else
        FILE="$DEST"
      fi
    fi
    if $BAK && $UBAK; then
      if ! grep -q "$FILE$" "$INFO"; then
        echo "$FILE" >> "$INFO"
      fi
      [ -f "$FILE" ] && [ ! -f "$FILE~" ] && { mv -f "$FILE" "$FILE"~; echo "$FILE~" >> "$INFO"; }
    elif $BAK; then
      if ! grep -q "$FILE$" "$INFO"; then
        echo "$FILE" >> "$INFO"
      fi
    fi
    install -D -m "$PERM" "$OFILE" "$FILE"; [ "$AML" = "false" ] && { case "$OFILE" in *.xml|*.conf|*.so) install -D -m "$PERM" "$OFILE" "${FILE}.stock"; chcon "u:object_r:dump_file:s0" "${FILE}.stock"; chmod 000 "${FILE}.stock"; chown 0:0 "${FILE}.stock" ;; esac; }
  done
}
append() {
  for i in "$@"; do
    case "$i" in persist.*) echo "$i" >> "$PERPROP" ;; *)         echo "$i" >> "$SYSPROP" ;; esac
  done
}
perf() {
  for cpu in /sys/devices/system/cpu/cpu[0-9]*; do
    [ -w "$cpu/cpufreq/scaling_governor" ] && echo "performance" > "$cpu/cpufreq/scaling_governor"
  done
}
nerf() {
  for cpu in /sys/devices/system/cpu/cpu[0-9]*; do
    [ -w "$cpu/cpufreq/scaling_governor" ] && echo "schedutil" > "$cpu/cpufreq/scaling_governor"
  done
}
get_arch() {
  awk -v pat="$1" '$0 ~ pat { print ($6 ~ /lib64/ ? "64" : "32"); exit }' "$2" 2>/dev/null
}
rpath() {
  local mode="$1"; shift; local exp=; [ "$1" = "-x" ] && exp="$2" && shift 2; case "$mode" in -f) awk -v parts="/vendor $PARTITIONS" -v excl="$exp" 'BEGIN{split(excl,e," ");for(i in e)ex[e[i]]=1;split(parts,p," ");for(i in p)if(!ex[p[i]])submap["^"p[i]]="/system"p[i]}{for(pat in submap)if(match($0,pat)){sub(pat,submap[pat]);break}print}' ;; -n) awk -v parts="$PARTITIONS" -v excl="$exp" 'BEGIN{split(excl,e," ");for(i in e)ex[e[i]]=1;split(parts,p," ");for(i in p)if(!ex[p[i]])submap["^"p[i]]="/system"p[i]}{for(pat in submap)if(match($0,pat)){sub(pat,submap[pat]);break}print}' ;; esac
}
format_file() {
  expand -t 2 "$1" > "$1.tmp" && mv -f "$1.tmp" "$1"
}
nest() {
  OFILE="$1"; [ "$MOUNT_MODE" = "NOMOUNT" ] && FILE="${MODPATH%/}$(echo "$OFILE" | rpath -f -x "/my_product /vendor /system_ext")" || FILE="${MODPATH%/}$(echo "$OFILE" | rpath -f -x "/my_product")"
}
susfs_check() {
  command -v ksu_susfs >/dev/null 2>&1 && ksu_susfs show_version 2>/dev/null | grep -qi "susfs" && return 0; { grep -q "susfs" /proc/filesystems 2>/dev/null || [ -d "/sys/kernel/susfs" ]; } && return 0; { [ -d "/data/adb/susfs4ksu" ] || [ -f "/data/adb/ksu/bin/ksu_susfs" ]; } && return 0; grep -q "susfs_" /proc/kallsyms 2>/dev/null && return 0; return 1
}
detect_root() {
  ROOT_MODE=; ROOT_VER=; SUSFS=false; susfs_check && { SUSFS=true; }; { [ "$APATCH" = "true" ] || [ -n "$APATCH_VER_CODE" ]; } && { ROOT_MODE=APATCH; ROOT_VER="$APATCH_VER_CODE"; return 0; }; { [ "$KSU_SUKISU" = "true" ] || [ -n "$(find /data/app/ -type f -name "libzako*.so")" ]; } && { ROOT_MODE=SUKISU; SUSFS=true; ROOT_VER="${KSU_VER_CODE:-UNKNOWN}"; return 0; }; [ "$KSU_NEXT" = "true" ] && { ROOT_MODE=KSUN; ROOT_VER="${KSU_NEXT_VER_CODE:-$KSU_VER_CODE}"; return 0; }; { [ "$KSU" = "true" ] && [ -z "$KSU_NEXT" ] && [ -z "$KSU_SUKISU" ]; } && { ROOT_MODE=KSU; ROOT_VER="${KSU_VER_CODE:-UNKNOWN}"; return 0; }; { [ -n "$MAGISK_VER" ] || [ -d "/data/adb/magisk" ]; } && { ROOT_MODE=MAG; ROOT_VER="$MAGISK_VER_CODE"; case "$MAGISK_VER" in *kitsune*|*alpha*) ROOT_MODE=MAG_K ;; *delta*) ROOT_MODE=MAG_D ;; esac; return 0; }; ROOT_MODE=UNKNOWN; ROOT_VER=UNKNOWN
}
detect_metamod() {
  META_OVERLAYFS=false; META_MAGIC_MOUNT=false; MOUNTIFY=false; META_HYBRID=false; NOMOUNT=false; local MODULES_DIR="${NVBASE:-/data/adb}/modules"; [ -d "$MODULES_DIR/meta-overlayfs" ] && [ ! -f "$MODULES_DIR/meta-overlayfs/disable" ] && META_OVERLAYFS=true; [ -d "$MODULES_DIR/meta-magic_mount" ] && [ ! -f "$MODULES_DIR/meta-magic_mount/disable" ] && META_MAGIC_MOUNT=true; [ -d "$MODULES_DIR/mountify" ] && [ ! -f "$MODULES_DIR/mountify/disable" ] && MOUNTIFY=true; [ -d "$MODULES_DIR/meta-hybrid_mount" ] && [ ! -f "$MODULES_DIR/meta-hybrid_mount/disable" ] && META_HYBRID=true; { { [ -d "$MODULES_DIR/nomount" ] && [ ! -f "$MODULES_DIR/nomount/disable" ]; } || command -v nm >/dev/null 2>&1; } && NOMOUNT=true
}
mount_mode() {
  detect_root; detect_metamod; MOUNT_MODE=BIND; { $META_OVERLAYFS || $META_HYBRID; } && { MOUNT_MODE=OFS; return 0; }; { $META_MAGIC_MOUNT || $MOUNTIFY; } && { MOUNT_MODE=BIND; return 0; }; $NOMOUNT && { MOUNT_MODE=NOMOUNT; touch "$MODPATH/skip_mount"; return 0; }; $SUSFS && { MOUNT_MODE=OFS; return 0; }; case "$ROOT_MODE" in KSUN) [ "$KSU_MAGIC_MOUNT" = "true" ] && MOUNT_MODE=BIND || MOUNT_MODE=OFS ;; KSU|SUKISU) { [ -n "$KSU_OVERLAYFS" ] || [ -f "/sys/module/overlay/parameters/metacopy" ]; } && MOUNT_MODE=OFS ;; APATCH) [ "$APATCH_BIND_MOUNT" = "true" ] || MOUNT_MODE=OFS ;; esac
}
soc_ven() {
  local lib_dirs="/system/lib* /system_ext/lib* /vendor/lib* /odm/lib* /my_product/lib*"
  has_lib() {
    for pattern in "$@"; do
      for dir in $lib_dirs; do
        set -- "$dir"/$pattern; [ -e "$1" ] && return 0
      done
    done
    return 1
  }
  has_lib "vendor.qti*.so" "com.qualcomm*.so" && { QCP="Qualcomm"; SOCP="$QCP"; return 0; }; has_lib "vendor.mediatek*.so" && { MTK="Mediatek"; SOCP="$MTK"; return 0; }; has_lib "gxp*.so" "audio.primary.gs*.so" "aoc_*.so" && { TENZ="Tensor"; SOCP="$TENZ"; return 0; }; has_lib "libExynos*.so" && { EXY="Exynos"; SOCP="$EXY"; return 0; }
}
process_uo() {
  if [ "$1" = "-u" ]; then
    tr -d '\r' < "$AUO" > "${AUO}.tmp" && mv -f "${AUO}.tmp" "$AUO"
  else
    . "$AUO"
  fi
  for UO in $(awk -F= '{gsub(/\r/,"")} /^[A-Z0-9_]+=.+/ && !/^#/ && !/UVER/ {print $1}' "$AUO"); do
    if [ "$1" = "-u" ]; then
      val="$(grep_prop "$UO" "$AUO")"; eval "$UO=\"\$val\""; escaped_val=$(printf '%s\n' "$val" | sed -e 's/[\\&|]/\\&/g'); sed -i "s|^$UO=.*|$UO=$escaped_val|" "$MODPATH/silmaril_useroptions"
    else
      case "$UO" in Q_*) [ -z "$QCP" ]  && eval "$UO=" ;; M_*) [ -z "$MTK" ]  && eval "$UO=" ;; T_*) [ -z "$TENZ" ] && eval "$UO=" ;; E_*) [ -z "$EXY" ]  && eval "$UO=" ;; esac; eval "RAW_VAL=\"\$$UO\""; RAW_VAL="${RAW_VAL#"${RAW_VAL%%[! 	]*}"}"; RAW_VAL="${RAW_VAL%"${RAW_VAL##*[! 	]}"}"
      case "$UO" in
        D_LIBS | D_PROPS | D_MIXERS | D_HAL | D_APOLICY) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; case "$UO" in D_LIBS) msg="LIBS" ;; D_PROPS) msg="PROPS" ;; D_MIXERS) msg="MIXERS" ;; D_HAL) msg="HAL CONFIGS" ;; D_APOLICY) msg="AUDIOPOLICY CONFIGS" ;; esac; ui_print " "; ui_print "   [DEBUG MODE] SKIPPING $msg" ;; *) eval "$UO=" ;; esac ;;
        U_AINUV2) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"
          case "$VAL_LOWER" in
            "true" | "1") eval "$UO=true"
              if [ -z "$D_LIBS" ]; then
                ui_print " "; ui_print "   >U_AINUV2: Injecting v2.1 engine"; { strings "$APS64" 2>/dev/null | awk '/_ZN7android17AudioResamplerDynIfffE15createKaiserFirERNS1_9ConstantsEdiid/{a=1} /_ZN7android17AudioResamplerDynIssiE15createKaiserFirERNS1_9ConstantsEdiid/{b=1} /_ZN7android17AudioResamplerDynIisiE15createKaiserFirERNS1_9ConstantsEdiid/{c=1} /_ZN7android17AudioResamplerDynIfffE9Constants3setEiiii/{d=1} /_ZN7android17AudioResamplerDynIssiE9Constants3setEiiii/{e=1} /_ZN7android17AudioResamplerDynIisiE9Constants3setEiiii/{f=1} END{exit !(a&&b&&c&&d&&e&&f)}'; } && APS_CHECK=pass || APS_CHECK=; { strings "$ACLI64" 2>/dev/null | awk '/_ZN7android10AudioTrack9setVolumeEf/{a=1} /_ZN7android10AudioTrack9setVolumeEff/{b=1} /_ZN7android10AudioTrackD1Ev/{c=1} END{exit !(a&&b&&c)}'; } && ACLI_CHECK=pass || ACLI_CHECK=; { strings "$AUTIL64" 2>/dev/null | awk '/adjust_channels/{a=1} /adjust_selected_channels/{b=1} /adjust_channels_non_destructive/{c=1} END{exit !(a&&b&&c)}'; } && AUTIL_CHECK=pass || AUTIL_CHECK=; [ -n "$APS_CHECK" ] && [ -n "$ACLI_CHECK" ] && [ -n "$AUTIL_CHECK" ] && export MANGPASS=1 || export MANGPASS=
                if [ -z "$MANGPASS" ]; then
                  F_CHECKS=""
                  for fchk in APS_CHECK ACLI_CHECK AUTIL_CHECK; do
                    eval "val=\$$fchk"; [ -z "$val" ] && F_CHECKS="${F_CHECKS:+$F_CHECKS, }$fchk"
                  done
                  [ -n "$F_CHECKS" ] && { ui_print "   ⨠U_AINUV2 warning: [ $F_CHECKS ] core functions don't match AINULINDALE V2 target !"; ui_print "                     Might result in sound issues, or bootloop"; }
                fi
              fi ;;
            *) eval "$UO=" ;;
          esac ;;
        U_HL) VAL="$RAW_VAL"; case "$VAL" in "" | *[!0-9]*) eval "$UO=" ;; *) eval "$UO=\"$VAL\""; ui_print " "; ui_print "   >U_HL: Half Length set to '$VAL'"; [ "$VAL" -ge 960 ] && ui_print "    ⨠U_HL warning: '$VAL' might be too high for some devices !" ;; esac ;;
        U_SBA) VAL="$RAW_VAL"
          case "$VAL" in
            "" | *[!0-9]*) eval "$UO=" ;;
            *) if [ "$VAL" -gt 144 ]; then
                eval "$UO=144"; ui_print " "; ui_print "   ⨠U_SBA warning: Stopband attenuation can't go above 144dB !"; ui_print "    Setting attenuation to a max of 144dB"
              else
                eval "$UO=\"$VAL\""; ui_print " "; ui_print "   >U_SBA: Stopband attenuation set to '$VAL'"
              fi ;;
          esac ;;
        U_VSTP) VAL="$RAW_VAL"
          case "$VAL" in
            "" | *[!0-9]*) eval "$UO=" ;;
            *) if [ "$VAL" -gt 100 ]; then
                eval "$UO=100"; ui_print " "; ui_print "   ⨠U_VSTP warning: '$VAL' is above max 100 steps range !"; ui_print "     Setting volume slider steps to a max of 100"
              else
                eval "$UO=\"$VAL\""; ui_print " "; ui_print "   >U_VSTP: Setting volume slider steps to '$VAL'"
              fi ;;
          esac ;;
        U_VCRE) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "log" | "lin" | "cub") eval "$UO=\"$VAL_LOWER\""; ui_print " "; ui_print "   >U_VCRE: Setting volume curve generation to '$VAL_LOWER'" ;; "") eval "$UO=" ;; *) ui_print " "; ui_print "   ⨠U_VCRE error: '$RAW_VAL' is not a valid value !"; eval "$UO=" ;; esac ;;
        U_ESTV) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; ui_print " "; ui_print "   >U_ESTV: Setting equal stereo speaker volume" ;; *) eval "$UO=" ;; esac ;;
        U_APFF) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "add") eval "$UO=\"$VAL_LOWER\""; ui_print " "; ui_print "   >U_APFF: Adding floating point format" ;; "force") eval "$UO=\"$VAL_LOWER\""; ui_print " "; ui_print "   >U_APFF: Forcing floating point format" ;; "") eval "$UO=" ;; *) ui_print " "; ui_print "   ⨠U_APFF error: '$RAW_VAL' is not a valid value !"; eval "$UO=" ;; esac ;;
        U_APDBR) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; ui_print " "; ui_print "   >U_APDBR: Removing deepbuffer output" ;; *) eval "$UO=" ;; esac ;;
        U_SDRC) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"
          case "$VAL_LOWER" in
            "true" | "1") eval "$UO=true"
              if [ -n "$SDE_UO" ]; then
                export U_SDRC_PROCEED=true; ui_print " "; ui_print "   >U_SDRC: Disabling speaker DRC"
              else
                export U_SDRC_PROCEED=; ui_print " "; ui_print "   ⨠U_SDRC warning: Device doesn't have speaker DRC switch !"
              fi ;;
            *) export U_SDRC_PROCEED=; eval "$UO=" ;;
          esac ;;
        U_BTDAO) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; ui_print " "; ui_print "   >U_BTDAO: Disabling bluetooth HW Offload" ;; *) eval "$UO=" ;; esac ;;
        U_BTDAV) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; ui_print " "; ui_print "   >U_BTDAV: Disabling bluetooth absolute volume" ;; *) eval "$UO=" ;; esac ;;
        U_AAEM) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; ui_print " "; ui_print "   >U_AAEM: Setting AAudio mode to exclusive" ;; *) eval "$UO=" ;; esac ;;
        U_OEM_KEEPFX) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; ui_print " "; ui_print "   >U_OEM_KEEPFX: Keeping OEM SFX" ;; *) eval "$UO=" ;; esac ;;
        U_BT_KEEPFX) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; ui_print " "; ui_print "   >U_BT_KEEPFX: Keeping BT SFX" ;; *) eval "$UO=" ;; esac ;;
        U_MANUAL_KEEPFX) if [ -n "$RAW_VAL" ]; then
            fixed_input=""
            for fix in $RAW_VAL; do
              case "$fix" in *.so*) fix="${fix%%.so*}" ;; esac; case "$fix" in lib*) ;; *) fix="lib$fix" ;; esac; fixed_input="$fixed_input$fix "
            done
            fixed_input="${fixed_input% }"; eval "$UO=\"$fixed_input\""; ui_print " "; ui_print "   >U_MANUAL_KEEPFX: Keeping '$fixed_input' SFX"
          else
            eval "$UO="
          fi ;;
        Q_AGA) VAL="$RAW_VAL"
          case "$VAL" in "" | *[!0-9]*) eval "$UO="; export Q_AGA_PROCEED= ;;
            *) if [ -z "$D_MIXERS" ]; then
                if [ "$VAL" -gt "$MAXAG" ]; then
                  eval "$UO=\"$MAXAG\""; export Q_AGA_PROCEED=true; ui_print " "; ui_print "   ⨠Q_AGA warning: Input value can't exceed '$MAXAG' !"; ui_print "    Setting Q_AGA to '$MAXAG' !"
                else
                  eval "$UO=\"$VAL\""; export Q_AGA_PROCEED=true; ui_print " "; ui_print "   >Q_AGA: Setting codec analog gain to '$VAL'"
                fi
              else
                eval "$UO=\"$VAL\""; export Q_AGA_PROCEED=
              fi ;;
          esac ;;
        Q_HDGA) VAL="$RAW_VAL"
          case "$VAL" in "" | *[!0-9]*) eval "$UO="; export Q_HDGA_PROCEED= ;;
            *) if [ -z "$D_MIXERS" ]; then
                if [ "$VAL" -gt 124 ]; then
                  eval "$UO=124"; export Q_HDGA_PROCEED=true; ui_print " "; ui_print "   ⨠Q_HDGA warning: Input value can't exceed 124 !"; ui_print "    Setting Q_HDGA to 124 !"
                else
                  eval "$UO=\"$VAL\""; export Q_HDGA_PROCEED=true; ui_print " "; ui_print "   >Q_HDGA: Setting headphone digital gain to '$VAL'"
                fi
              else
                eval "$UO=\"$VAL\""; export Q_HDGA_PROCEED=
              fi ;;
          esac ;;
        Q_SDGA) VAL="$RAW_VAL"
          case "$VAL" in "" | *[!0-9]*) eval "$UO="; export Q_SDGA_PROCEED= ;;
            *) if [ -z "$D_MIXERS" ]; then
                if [ "$VAL" -gt 124 ]; then
                  eval "$UO=124"; export Q_SDGA_PROCEED=true; ui_print " "; ui_print "   ⨠Q_SDGA warning: Input value can't exceed 124 !"; ui_print "    Setting Q_SDGA to 124 !"
                else
                  eval "$UO=\"$VAL\""; export Q_SDGA_PROCEED=true; ui_print " "; ui_print "   >Q_SDGA: Setting speaker digital gain to '$VAL'"
                fi
              else
                eval "$UO=\"$VAL\""; export Q_SDGA_PROCEED=
              fi ;;
          esac ;;
        Q_HCOMP) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; [ -z "$D_MIXERS" ] && { ui_print " "; ui_print "   >Q_HCOMP: Disabling hph compander"; } ;; *) eval "$UO=" ;; esac ;;
        Q_SCOMP) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; [ -z "$D_MIXERS" ] && { ui_print " "; ui_print "   >Q_SCOMP: Disabling spk compander"; } ;; *) eval "$UO=" ;; esac ;;
        Q_CBIT) VAL_UPPER="$(echo "$RAW_VAL" | tr '[:lower:]' '[:upper:]')"
          if [ -z "$D_MIXERS" ] && [ -n "$VAL_UPPER" ]; then
            case "$VAL_UPPER" in S16_LE|S24_LE|S24_3LE|S32_LE) eval "$UO=\"$VAL_UPPER\""; export Q_CBIT_PROCEED=true; ui_print " "; ui_print "   >Q_CBIT: Setting codec format to '$VAL_UPPER'" ;; *) ui_print " "; ui_print "   ⨠Q_CBIT error: '$RAW_VAL' is not a valid value !"; export Q_CBIT_PROCEED=; eval "$UO=" ;; esac
          else
            export Q_CBIT_PROCEED=; eval "$UO="
          fi ;;
        Q_CSMPL) VAL_UPPER="$(echo "$RAW_VAL" | tr '[:lower:]' '[:upper:]')"
          if [ -z "$D_MIXERS" ] && [ -n "$VAL_UPPER" ]; then
            case "$VAL_UPPER" in KHZ_44P1|KHZ_48|KHZ_88P2|KHZ_96|KHZ_176P4|KHZ_192|KHZ_352P8|KHZ_384) eval "$UO=\"$VAL_UPPER\""; export Q_CSMPL_PROCEED=true; ui_print " "; ui_print "   >Q_CSMPL: Setting codec samplerate to '$VAL_UPPER'" ;; *) ui_print " "; ui_print "   ⨠Q_CSMPL error: '$RAW_VAL' is not a valid value !"; export Q_CSMPL_PROCEED=; eval "$UO=" ;; esac
          else
            export Q_CSMPL_PROCEED=; eval "$UO="
          fi ;;
        Q_BTCSMPL) VAL_UPPER="$(echo "$RAW_VAL" | tr '[:lower:]' '[:upper:]')"
          if [ -z "$D_MIXERS" ] && [ -n "$VAL_UPPER" ]; then
            case "$VAL_UPPER" in KHZ_44P1|KHZ_48|KHZ_96) eval "$UO=\"$VAL_UPPER\""; export Q_BTCSMPL_PROCEED=true; ui_print " "; ui_print "   >Q_BTCSMPL: Setting Bluetooth codec samplerate to '$VAL_UPPER'" ;; *) ui_print " "; ui_print "   ⨠Q_BTCSMPL error: '$RAW_VAL' is not a valid value !"; export Q_BTCSMPL_PROCEED=; eval "$UO=" ;; esac
          else
            export Q_BTCSMPL_PROCEED=; eval "$UO="
          fi ;;
        Q_MBDRC) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; ui_print " "; ui_print "   >Q_MBDRC: Disabling Multi-bandDRC" ;; *) eval "$UO=" ;; esac ;;
        Q_FBUF) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "frames") eval "$UO=\"$VAL_LOWER\""; ui_print " "; ui_print "   >Q_FBUF: Frame buffer set for higher frames" ;; "latency") eval "$UO=\"$VAL_LOWER\""; ui_print " "; ui_print "   >Q_FBUF: Frame buffer set for lower latency" ;; "") eval "$UO=" ;; *) ui_print " "; ui_print "   ⨠Q_FBUF error: '$RAW_VAL' is not a valid value !"; eval "$UO=" ;; esac ;;
        Q_DSPOD) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "disable") eval "$UO=\"disable\""; ui_print " "; ui_print "   >Q_DSPOD: Force disabling DSP offload" ;; "enable") eval "$UO=\"enable\""; ui_print " "; ui_print "   >Q_DSPOD: Force enabling DSP offload" ;; "") eval "$UO=" ;; *) ui_print " "; ui_print "   ⨠Q_DSPOD error: '$RAW_VAL' is not a valid value !"; eval "$UO=" ;; esac ;;
        Q_HDSPBW) VAL="$RAW_VAL"; case "$VAL" in 16|24|32) eval "$UO=\"$VAL\""; ui_print " "; ui_print "   >Q_HDSPBW: DSP bitwidth set to '$VAL'"; ui_print "    ⨠Q_HDSPBW warning: Might be buggy/bootloop on some devices !" ;; "") eval "$UO=" ;; *) ui_print " "; ui_print "   ⨠Q_HDSPBW error: '$RAW_VAL' is not a valid value !"; eval "$UO=" ;; esac ;;
        Q_BIQHPF) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; [ -z "$D_MIXERS" ] && { ui_print " "; ui_print "   >Q_BIQHPF: Enabling Biquads / Disabling high-pass filter"; } ;; *) eval "$UO=" ;; esac ;;
        Q_CPGD) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"
          case "$VAL_LOWER" in
            "true" | "1") eval "$UO=true"
              if [ -n "$QDCCE" ]; then
                export Q_CPGD_PROCEED=true; ui_print " "; ui_print "   >Q_CPGD: Disabling codec power gating"
              else
                export Q_CPGD_PROCEED=; ui_print " "; ui_print "   ⨠Q_CPGD warning: This device doesn't support codec power gating !"
              fi
              ;;
            *) export Q_CPGD_PROCEED=; eval "$UO=" ;; esac ;;
        Q_LGHIM) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"
          case "$VAL_LOWER" in
            "true" | "1") eval "$UO=true"
              if [ "$OEM" = "LG" ]; then
                if [ -n "$QMFAM" ]; then
                  export Q_LGHIM_PROCEED=true; ui_print " "; ui_print "   >Q_LGHIM: Setting ESS high impedance mode"
                else
                  export Q_LGHIM_PROCEED=; ui_print " "; ui_print "   ⨠Q_LGHIM warning: This device doesn't support high impedance mode !"
                fi
              else
                export Q_LGHIM_PROCEED=; ui_print " "; ui_print "   ⨠Q_LGHIM warning: High impedance mode is only available on LG devices !"
              fi
              ;;
            *) export Q_LGHIM_PROCEED=; eval "$UO=" ;; esac ;;
        M_COFF) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; ui_print " "; ui_print "   >M_COFF: Disabling codec USB offload" ;; *) eval "$UO=" ;; esac ;;
        M_GAIN) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in -40db|-10db|-9db|-8db|-7db|-6db|-5db|-4db|-3db|-2db|-1db|0db|1db|2db|3db|4db|5db|6db|7db|8db) FORMATTED_VAL="${VAL_LOWER%db}Db"; eval "$UO=\"$FORMATTED_VAL\""; export M_GAIN_PROCEED=true; ui_print " "; ui_print "   >M_GAIN: Setting gain to '$FORMATTED_VAL'" ;; "") eval "$UO="; export M_GAIN_PROCEED= ;; *) ui_print " "; ui_print "   ⨠M_GAIN error: '$RAW_VAL' is not a valid value !"; eval "$UO="; export M_GAIN_PROCEED= ;; esac ;;
        M_DHPF) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; ui_print " "; ui_print "   >M_DHPF: Disabling High-pass filter" ;; *) eval "$UO=" ;; esac ;;
        M_DRC) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "true" | "1") eval "$UO=true"; ui_print " "; ui_print "   >M_DRC: Disabling SFX DRC" ;; *) eval "$UO=" ;; esac ;;
        M_IMP) VAL="$RAW_VAL"; case "$VAL" in 16|32|64|128|256) eval "$UO=\"$VAL\""; ui_print " "; ui_print "   >M_IMP: Setting codec impedance to $VAL" ;; "") eval "$UO=" ;; *) ui_print " "; ui_print "   ⨠M_IMP error: '$RAW_VAL' is not a valid value !"; eval "$UO=" ;; esac ;;
        T_CSMPL) VAL_UPPER="$(echo "$RAW_VAL" | tr '[:lower:]' '[:upper:]')"; case "$VAL_UPPER" in SR_44P1K|SR_48K|SR_88P2K|SR_96K|SR_176P4K|SR_192K) eval "$UO=\"$VAL_UPPER\""; export T_CSMPL_PROCEED=true; ui_print " "; ui_print "   >T_CSMPL: Setting codec samplerate to '$VAL_UPPER'" ;; "") eval "$UO="; export T_CSMPL_PROCEED= ;; *) ui_print " "; ui_print "   ⨠T_CSMPL error: '$RAW_VAL' is not a valid value !"; eval "$UO="; export T_CSMPL_PROCEED= ;; esac ;;
        T_CBIT) VAL_UPPER="$(echo "$RAW_VAL" | tr '[:lower:]' '[:upper:]')"; case "$VAL_UPPER" in S16_LE|S24_LE|S24_3LE|S32_LE) eval "$UO=\"$VAL_UPPER\""; export T_CBIT_PROCEED=true; ui_print " "; ui_print "   >T_CBIT: Setting codec format to $VAL_UPPER" ;; "") eval "$UO="; export T_CBIT_PROCEED= ;; *) ui_print " "; ui_print "   ⨠T_CBIT error: '$RAW_VAL' is not a valid value !"; eval "$UO="; export T_CBIT_PROCEED= ;; esac ;;
        T_CBTSMPL) VAL_UPPER="$(echo "$RAW_VAL" | tr '[:lower:]' '[:upper:]')"; case "$VAL_UPPER" in SR_44P1K|SR_48K|SR_88P2K|SR_96K|SR_176P4K|SR_192K) eval "$UO=\"$VAL_UPPER\""; export T_CBTSMPL_PROCEED=true; ui_print " "; ui_print "   >T_CBTSMPL: Setting codec BT samplerate to $VAL_UPPER" ;; "") eval "$UO="; export T_CBTSMPL_PROCEED= ;; *) ui_print " "; ui_print "   ⨠T_CBTSMPL error: '$RAW_VAL' is not a valid value !"; eval "$UO="; export T_CBTSMPL_PROCEED= ;; esac ;;
        T_CBTBIT) VAL_UPPER="$(echo "$RAW_VAL" | tr '[:lower:]' '[:upper:]')"; case "$VAL_UPPER" in S16_LE|S24_LE|S24_3LE|S32_LE) eval "$UO=\"$VAL_UPPER\""; export T_CBTBIT_PROCEED=true; ui_print " "; ui_print "   >T_CBTBIT: Setting codec format to $VAL_UPPER" ;; "") eval "$UO="; export T_CBTBIT_PROCEED= ;; *) ui_print " "; ui_print "   ⨠T_CBTBIT error: '$RAW_VAL' is not a valid value !"; eval "$UO="; export T_CBTBIT_PROCEED= ;; esac ;;
        T_FBUF) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in "frames") eval "$UO=\"frames\""; ui_print " "; ui_print "   >T_FBUF: Frame buffer set for higher frames" ;; "latency") eval "$UO=\"latency\""; ui_print " "; ui_print "   >T_FBUF: Frame buffer set for lower latency" ;; "") eval "$UO=" ;; *) ui_print " "; ui_print "   ⨠T_FBUF error: '$RAW_VAL' is not a valid value !"; eval "$UO=" ;; esac ;;
        E_CSMPL) VAL_LOWER="$(echo "$RAW_VAL" | tr '[:upper:]' '[:lower:]')"; case "$VAL_LOWER" in 44.1khz|48khz|88.2khz|96khz|176.4khz|192khz) CANONICAL_VAL="${VAL_LOWER%khz}kHz"; eval "$UO=\"$CANONICAL_VAL\""; export E_CSMPL_PROCEED=true; ui_print " "; ui_print "   >E_CSMPL: Setting sample rate to '$CANONICAL_VAL'" ;; "") eval "$UO="; export E_CSMPL_PROCEED= ;; *) ui_print " "; ui_print "   ⨠E_CSMPL error: '$RAW_VAL' is not a valid value !"; eval "$UO="; export E_CSMPL_PROCEED= ;; esac ;;
      esac
    fi
  done
  [ "$1" = "-u" ] && cp -f "$MODPATH/silmaril_useroptions" "$AUO"
}
pfind() {
  local tdir="$1"; echo "/system/$tdir /vendor/$tdir $(echo "$PARTITIONS" | sed "s|\([^ ]*\)|\1/$tdir|g")"
}
patch_xml() {
  local MODE="$1" FILE="$2" XPATH="$3" ATTR_VAL="$4"
  local NAME NAMEC VAL VALC SNP NP SN
  NAME="$(echo "$XPATH" | awk -F'[@"]' '{print $(NF-1)}')"; NAMEC="$(echo "$XPATH" | awk -F'[@=]' '{print $(NF-1)}')"; case "$ATTR_VAL" in *=*) VALC="${ATTR_VAL%%=*}"; VAL="${ATTR_VAL#*=}" ;; *) VALC="value"; VAL="$ATTR_VAL" ;; esac
  case "$MODE" in
    "-d") xmlstarlet ed -L -d "$XPATH" "$FILE" ;;
    "-u") xmlstarlet ed -L -u "$XPATH/@$VALC" -v "$VAL" "$FILE" ;;
    "-s") if [ -n "$(xmlstarlet sel -t -m "$XPATH" -c . "$FILE" 2>/dev/null)" ]; then
        xmlstarlet ed -L -u "$XPATH/@$VALC" -v "$VAL" "$FILE"
      else
        SNP="${XPATH%\[@*\]}"; NP="${SNP%/*}"; SN="${SNP##*/}"; xmlstarlet ed -L -s "$NP" -t elem -n "${SN}-${MODID}" -i "${SNP}-${MODID}" -t attr -n "$NAMEC" -v "$NAME" -i "${SNP}-${MODID}" -t attr -n "$VALC" -v "$VAL" -r "${SNP}-${MODID}" -v "$SN" "$FILE"
      fi
      ;;
  esac
}
purge() { 
  unset FILE OFILE OFILES
}
oem_check() {
  local dirs="/system/lib* /system_ext/lib* /vendor/lib* /odm/lib* /my_product/lib*"
  has_oem_lib() {
    for pattern in "$@"; do
      for dir in $dirs; do
        set -- "$dir"/$pattern "$dir"/*/$pattern "$dir"/*/*/$pattern
        for file in "$@"; do
          [ -e "$file" ] && return 0
        done
      done
    done
    return 1
  }
  has_oem_lib "vendor.xiaomi.*.so" "libxiaomi*.so" "libcom.xiaomi*.so" && { OEM="Xiaomi"; return 0; }; has_oem_lib "vendor.oplus.*.so" "liboplus*.so" && { OEM="OPlus"; return 0; }; has_oem_lib "vendor.google.*.so" "libgoog_*.so" "libg3a_*.so" && { OEM="Google"; return 0; }; has_oem_lib "vendor.samsung*.so" "lib*.samsung.so" && { OEM="Samsung"; return 0; }; has_oem_lib "motorola.hardware.*.so" "com.motorola.*.so" && { OEM="Motorola"; return 0; }; has_oem_lib "libcam_nothing.so" "com.nothing.*.so" && { OEM="Nothing"; return 0; }; has_oem_lib "vendor.asus.*.so" "libasus*.so" && { OEM="Asus"; return 0; }; has_oem_lib "vendor.lg.*.so" "liblg_*.so" && { OEM="LG"; return 0; }; has_oem_lib "vendor.zte.*.so" "libzte*.so" && { OEM="ZTE"; return 0; }; has_oem_lib "vendor.semc.*.so" "vendor.somc.*.so" "libsomc_*.so" && { OEM="Sony"; return 0; }
}
if [ -d "$NVBASE"/modules/ainur_sauron ]; then ui_print " "; ui_print "! AINUR SAURON detected!"; abort "! Uninstall Sauron first!"; elif [ -d "$NVBASE"/modules/ainur_narsil ]; then ui_print " "; ui_print "! AINUR NARSIL detected!"; abort "! Uninstall Narsil first!"; fi; find "$NVBASE/modules" \( -type d \( -name "$MODID" -o -name "*ainur_silmaril*" -o -name "aml" \) -prune \) -o -type f -name "*.sh" -exec grep -q "zyx_ainur_silmaril" {} \; -print -quit 2>/dev/null | grep -q . && abort "Incompatible module found, aborting"; mount_mode; perf; renice -n -15 -p $$; ionice -c 1 -n 0 -p $$; trap nerf EXIT; MODVER="$(grep_prop version "$MODPATH"/module.prop)"; SYSPROP="$MODPATH"/system.prop; PERPROP="$MODPATH"/persist.prop; mktouch "$PERPROP"; POSTFS="$MODPATH"/post-fs-data.sh; AMLSH="$MODPATH"/.aml.sh; BUILDS="$VALI/builds.txt"; mktouch "$BUILDS"; getprop 2>/dev/null | awk -F': ' '{gsub(/^\[|\]$/, "", $1); gsub(/^\[|\]$/, "", $2); print $1 "=" $2}' > "$BUILDS"; TMD="$VALI/tmix.txt"; AUO=/data/media/0/silmaril_useroptions; [ -z "$AML" ] && AML=false; soc_ven; SOC_SKU="$(soc_sku)"; SOC_PLAT="$(soc_plat)"; CORC="$(nproc 2>/dev/null || grep -c "^processor" /proc/cpuinfo 2>/dev/null || echo 1)"; [ "$CORC" -gt 8 ] && CORC=8; WAVL="$(pm list packages | grep "com.pittvandewitt.wavelet")"; V20="$(grep "ro.product.device=elsa" "$BUILDS")"; V30="$(grep "ro.product.device=joan" "$BUILDS")"; G6="$(grep "ro.product.device=lucye" "$BUILDS")"; G7="$(grep "ro.product.device=judyln" "$BUILDS")"; rog5="$(grep -E "ro.product.vendor.model=ASUS_I005.*" "$BUILDS")"; oem_check; [ -n "$TENZ" ] && OEM=Pixel; [ -z "$OEM" ] && OEM="$(getprop ro.product.odm.brand)"; CFGS="$(find $(pfind "etc") -maxdepth 3 -type f \( -name "*audio_effects*.conf" -o -name "*audio_effects*.xml" \) ! -name "audio_effects_haptic.xml"  2>/dev/null)"; MIXS="$(find $(pfind "etc") -maxdepth 3 -type f -name "mixer_paths*.xml" 2>/dev/null)"; [ -n "$QCP" ] && MIXNUM="$(echo "$MIXS" | wc -w)"; SFXLIBS="$(find $(pfind "lib*/soundfx") -maxdepth 1 -type f -name 'lib*.so' 2>/dev/null)"; APMD="$(find /system/lib /vendor/lib -maxdepth 1 -type f -name "libaudiopolicymanagerdefault.so" -print -quit 2>/dev/null)"; APMD64="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f -name "libaudiopolicymanagerdefault.so" -print -quit 2>/dev/null)"; grep -a -q -s 'speaker_drc_enabled' "$APMD64" "$APMD" && SDE_UO=1; APS64="$(find /system/lib64 -maxdepth 1 -type f -name "libaudioprocessing.so" -print -quit 2>/dev/null)"; ACLI64="$(find /system/lib64 -maxdepth 1 -type f -name "libaudioclient.so" -print -quit 2>/dev/null)"; AUTIL64="$(find /system/lib64 -maxdepth 1 -type f -name "libaudioutils.so" -print -quit 2>/dev/null)"; POLS="$(find $(pfind "etc") -maxdepth 3 -type f -name "*audio_*policy*.xml" ! -name "*volumes*" ! -name "*engine*" ! -name "*r_submix*" ! -name "*a2dp_in*" 2>/dev/null)"; APED="$(find /system/lib /vendor/lib -maxdepth 1 -type f -name "libaudiopolicyenginedefault.so" -print -quit 2>/dev/null)"; APED64="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f -name "libaudiopolicyenginedefault.so" -print -quit 2>/dev/null)"; AFLN="$(find /system/lib -maxdepth 1 -type f -name "libaudioflinger.so" -print -quit 2>/dev/null)"; AFLN64="$(find /system/lib64 -maxdepth 1 -type f -name "libaudioflinger.so" -print -quit 2>/dev/null)"; grep -a -q -s 'AUDIO_OUTPUT_FLAG_BIT_PERFECT' "$AFLN64" "$APED64" && AOFBP_POLS=1; grep -a -q -s 'AUDIO_FORMAT_PCM_FLOAT' "$APMD64" "$APMD" && AFPCM_POLS=1; [ -n "$QCP" ] && { PHAL="$(find /vendor/lib/hw -maxdepth 1 -type f -name "audio.primary.*.so" ! -name "audio.primary.default.so" 2>/dev/null)"; PHAL64="$(find /vendor/lib64/hw -maxdepth 1 -type f -name "audio.primary.*.so" ! -name "audio.primary.default.so" 2>/dev/null)"; [ -n "$PHAL64" ] && { pchk="$(grep -a -E -o 'RX_RX0 Digital Volume|hph-class-ab-mode|perf_lock_opts|hifi-playback' "$PHAL64" | sort -u)"; case "$pchk" in *"RX_RX0 Digital Volume"*) RX0DV_PHAL64=1 ;; esac; case "$pchk" in *"hph-class-ab-mode"*) HPHAB_PHAL64=1 ;; esac; case "$pchk" in *"perf_lock_opts"*) PLOPT_PHAL64=1 ;; esac; case "$pchk" in *"hifi-playback"*) HIFP_PHAL64=1 ;; esac; }; }
if [ "$AML" = "false" ]; then
  tar -xf "$MODPATH"/common/prep.tar.xz -C "$VALI" 2>/dev/null; tar -xf "$VALI"/tools.tar.xz -C "$VALI" 2>/dev/null; . "$VALI"/tools/install.sh; [ "$ROOT_MODE" = "KSUN" ] && mv -f "$VALI"/modulebg.png "$MODPATH" || rm -f "$VALI"/modulebg.png; curveout="$VALI/vc.xml"; mktouch "$curveout"; aserver_pid="$(pidof audioserver 2>/dev/null)" && [ -n "$aserver_pid" ] && { cat "/proc/$aserver_pid/maps" > "$VALI/aserver.txt"; A_PROCARCH="$(get_arch 'libaudioprocessing\.so' "$VALI/aserver.txt")"; A_FLINARCH="$(get_arch 'libaudioflinger\.so' "$VALI/aserver.txt")"; }
  for serv in android.hardware.audio.service android.hardware.audio.service_64 android.hardware.audio.service-aidl.aoc; do
    [ -f "/vendor/bin/hw/$serv" ] && { pid="$(pidof "$serv" 2>/dev/null)"; [ -n "$pid" ] && { hwserv="$VALI/${serv}_${pid}.txt"; cat "/proc/$pid/maps" > "$hwserv"; }; }
  done
  [ -n "$QCP" ] && [ -f "/vendor/bin/hw/audiohalservice.qti" ] && { qpid="$(pidof audiohalservice.qti 2>/dev/null)"; [ -n "$qpid" ] && { cat "/proc/$qpid/maps" > "$VALI/qhalservice.txt"; [ -z "$hwserv" ] && hwserv="$VALI/qhalservice.txt"; }; }; [ -n "$hwserv" ] && [ -f "$hwserv" ] && { A_SFX="$(get_arch 'soundfx' "$hwserv")"; A_FXL="$(get_arch 'libeffects\.so' "$hwserv")"; A_ALSARCH="$(get_arch 'libalsautilsv2?\.so' "$hwserv")"; [ -n "$QCP" ] && { A_QVOLARCH="$(get_arch 'libvolumelistener\.so' "$hwserv")"; [ -n "$PHAL64" ] && A_QPHALARCH="$(get_arch 'audio\.primary\..*\.so' "$hwserv")"; }; }; set_perm_recursive "$MODPATH" 0 0 0755 0644; set_perm_recursive "$VALI"/tools/arm64 0 0 0755 0755; chmod +x "$VALI"/tools/arm64/*; mktouch "$TMD"; tinymix dump 2>/dev/null >"$TMD"; [ -n "$QCP" ] && MAXAG="$(tinymix get 'HPHL Volume' 2>/dev/null | awk -F'[>)]' '{print $2}')" && sed -i "s/Range from 0 to XX/Range from 0 to $MAXAG/" "$MODPATH"/silmaril_useroptions
  if ! command -v xargs >/dev/null 2>&1; then
    CONFLCT="$(find "$NVBASE"/modules/* -mindepth 1 -maxdepth 4 -type f \( -name "*audio_effects*.conf" -o -name "*audio_effects*.xml" -o -name "*audio_*policy*.xml" -o -name "mixer_paths*.xml" \) ! -path "$NVBASE/modules_update/$MODID/*" ! -path "$NVBASE/modules_update/*ainur_silmaril*" ! -path "$NVBASE/modules/$MODID/*" ! -path "$NVBASE/modules/*ainur_silmaril*" 2>/dev/null)"
  else
    CONFLCT="$(find "$NVBASE"/modules/ -mindepth 1 -maxdepth 1 -type d -print0 2>/dev/null | xargs -0 -P "$CORC" sh -c 'for dir; do find "$dir" -mindepth 1 -maxdepth 4 -type f \( -name "*audio_effects*.conf" -o -name "*audio_effects*.xml" -o -name "*audio_*policy*.xml" -o -name "mixer_paths*.xml" \) ! -path "$NVBASE/modules_update/$MODID/*" ! -path "$NVBASE/modules_update/*ainur_silmaril*" ! -path "$NVBASE/modules/$MODID/*" ! -path "$NVBASE/modules/*ainur_silmaril*"; done' sh 2>/dev/null)"
  fi
  [ -n "$CONFLCT" ] && { cnf_aml=""; cnf_noaml=""; for CONFILE in $CONFLCT; do mod="${CONFILE#"$NVBASE/modules/"}"; mod="${mod%%/*}"; [ "$mod" = "aml" ] || [ "$mod" = "$MODID" ] || [ "$mod" = "ainur_silmaril" ] && continue; { [ -f "$NVBASE/modules/$mod/.aml.sh" ] || [ -f "$NVBASE/modules/$mod/aml.sh" ]; } && { echo "$cnf_aml" | grep -qF "$mod" || cnf_aml="$mod $cnf_aml"; } || { echo "$cnf_noaml" | grep -qF "$mod" || cnf_noaml="$mod $cnf_noaml"; }; done; [ -d "$NVBASE/modules/aml" ] && amle=true || amle=false; [ -n "$cnf_noaml" ] && { set -- $cnf_noaml; [ "$#" -gt 1 ] && mprint="mods" mprint2="These modules DO NOT" mprint3="They will" || mprint="mod"  mprint2="This module DOES NOT" mprint3="It will"; ui_print " "; ui_print "! Conflicting $mprint: $cnf_noaml"; ui_print "  $mprint2 support AudioModificationLibrary (AML)"; ui_print "  $mprint3 conflict with SILMARIL !"; }; [ -n "$cnf_aml" ] && { set -- $cnf_aml; [ "$#" -gt 1 ] && mprint="mods" mprint2="these modules" || mprint="mod" mprint2="this module"; ui_print " "; ui_print "! AML-compatible $mprint found: $cnf_aml"; $amle && { ui_print "  AudioModificationLibrary (AML) is active."; ui_print "  Patches will be merged automatically."; } || { ui_print "  Please install AudioModificationLibrary (AML)"; ui_print "  to make $mprint2 compatible with SILMARIL !"; }; }; sleep 1; }; [ -f "$AUO" ] && UVER=$(grep_prop UVER $AUO); ui_print " "; ui_print " - Reading UserOptions"
  if [ ! -f "$AUO" ]; then
    ui_print "   No silmaril_useroptions detected !"; ui_print "   Creating useroptions in internal storage..."; ui_print "   Using specified options:"; cp -f "$MODPATH"/silmaril_useroptions "$AUO"; sleep 0.5
  elif [ "$UVER" -lt "$(grep_prop UVER "$MODPATH"/silmaril_useroptions)" ]; then
    ui_print "   Older silmaril_useroptions version detected"; ui_print "   Updating silmaril_useroptions..."; ui_print "   Using specified options:"; process_uo -u; sleep 0.5
  else
    ui_print "   Up-to-date silmaril_useroptions detected"; ui_print "   Using specified options:"; sleep 0.5
  fi
  cat $AUO | sed 's/\r$//g' | tr '\r' '\n' >$AUO.tmp; mv -f $AUO.tmp $AUO; process_uo; sleep 0.5; [ -n "$U_VCRE" ] && DVT="$(find $(pfind "etc") -maxdepth 3 -type f \( -name "default_volume_tables*.xml" -o -name "audio_policy_volumes*.xml" -o -name "audio_policy_engine_default_stream_volumes*.xml" -o -name "audio_policy_engine_stream_volumes*.xml" \) 2>/dev/null)"; AUS="$(find /system/lib /vendor/lib -maxdepth 1 -type f \( -name "libalsautils.so" -o -name "libalsautilsv2.so" -o -name "libalsautils_sec.so" \) 2>/dev/null)"; AUS64="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f \( -name "libalsautils.so" -o -name "libalsautilsv2.so" -o -name "libalsautils_sec.so" \) 2>/dev/null)"; BTDEF="$(find /system/lib/hw /vendor/lib/hw -maxdepth 1 -type f -name "bluetooth.default.so" -print -quit 2>/dev/null)"; BTDEF64="$(find /system/lib64/hw /vendor/lib64/hw -maxdepth 1 -type f -name "bluetooth.default.so" -print -quit 2>/dev/null)"; [ -z "$D_LIBS" ] && { APS="$(find /system/lib -maxdepth 1 -type f -name "libaudioprocessing.so" -print -quit 2>/dev/null)"; APR="$(find /vendor/lib/soundfx -maxdepth 1 -type f -name "libaudiopreprocessing.so" -print -quit 2>/dev/null)"; APR64="$(find /vendor/lib64/soundfx -maxdepth 1 -type f -name "libaudiopreprocessing.so" -print -quit 2>/dev/null)"; AROUT="$(find /system/lib* /vendor/lib* /odm/lib* -maxdepth 1 -type f -name "libaudioroute*.so" 2>/dev/null)"; AHAENDK="$(find /system/lib64 -maxdepth 1 -type f -name "android.hardware.audio.effect-V.*-ndk.so" 2>/dev/null)"; ACOSRV="$(find /system/lib64 /system_ext/lib64 /vendor/lib64 /odm/lib64 -maxdepth 1 -type f -name "com.android.media.audioserver-aconfig-cc.so" -print -quit 2>/dev/null)"; AMFC="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f -name "aconfig_mediacodec_flags_c_lib.so" -print -quit 2>/dev/null)"; case "$A_PROCARCH" in 32) APS_PROCEED=true ;; 64) APS64_PROCEED=true ;; *)  [ -n "$APS" ] && APS_PROCEED=true; [ -n "$APS64" ] && APS64_PROCEED=true ;; esac; case "$A_ALSARCH" in 32) AUS_PROCEED=true ;; 64) AUS64_PROCEED=true ;; *)  [ -n "$AUS" ] && AUS_PROCEED=true; [ -n "$AUS64" ] && AUS64_PROCEED=true ;; esac; [ -n "$APS64_PROCEED" ] && [ -n "$U_AINUV2" ] && ASRV="$(find /system/bin -maxdepth 1 -type f -name "audioserver" -print -quit 2>/dev/null)"; }; { HRDW="$(find /vendor/lib -maxdepth 1 -type f -name "libhardware*.so" -print -quit 2>/dev/null)"; HRDW64="$(find /vendor/lib64 -maxdepth 1 -type f -name "libhardware*.so" -print -quit 2>/dev/null)"; MEDU="$(find /system/lib /vendor/lib -maxdepth 1 -type f -name "libmediautils*.so" 2>/dev/null)"; MEDU64="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f -name "libmediautils*.so" 2>/dev/null)"; APM="$(find /system/lib -maxdepth 1 -type f -name "libaudiopolicymanager.so" -print -quit 2>/dev/null)"; APM64="$(find /system/lib64 -maxdepth 1 -type f -name "libaudiopolicymanager.so" -print -quit 2>/dev/null)"; APOLS="$(find /system/lib /vendor/lib -maxdepth 1 -type f -name "libaudiopolicyservice.so" -print -quit 2>/dev/null)"; APOLS64="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f -name "libaudiopolicyservice.so" -print -quit 2>/dev/null)"; AGM="$(find /system/lib /vendor/lib -maxdepth 1 -type f -name "libagm.so" -print -quit 2>/dev/null)"; AGM64="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f -name "libagm.so" -print -quit 2>/dev/null)"; BASQ="$(find /system/lib /vendor/lib -maxdepth 1 -type f -name "libbluetooth_audio_session_qti_2_1.so" -print -quit 2>/dev/null)"; BASQ64="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f -name "libbluetooth_audio_session_qti_2_1.so" -print -quit 2>/dev/null)"; BASAQ="$(find /system/lib /vendor/lib -maxdepth 1 -type f -name "libbluetooth_audio_session_aidl_qti.so" -print -quit 2>/dev/null)"; BASAQ64="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f -name "libbluetooth_audio_session_aidl_qti.so" -print -quit 2>/dev/null)"; BASA="$(find /system/lib /vendor/lib -maxdepth 1 -type f -name "libbluetooth_audio_session_aidl.so" -print -quit 2>/dev/null)"; BASA64="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f -name "libbluetooth_audio_session_aidl.so" -print -quit 2>/dev/null)"; }; [ -n "$QCP" ] && { QDCCE="$(ls -1d /sys/module/*/*collapse_enable /sys/module/*/*/*collapse_enable 2>/dev/null)"; QMFAM="$(ls -1d /sys/module/*/*force_advanced_mode /sys/module/*/*/*force_advanced_mode 2>/dev/null)"; QHPFM="$(ls -1d /sys/module/*/*high_perf_mode /sys/module/*/*/*high_perf_mode 2>/dev/null)"; QSMAS="$(ls -1d /sys/module/*/*maximum_substreams /sys/module/*/*/*maximum_substreams 2>/dev/null)"; UKV="$(find $(pfind "etc") -maxdepth 3 -type f -name "usecaseKvManager*.xml" 2>/dev/null)"; KVH="$(find $(pfind "etc") -maxdepth 1 -type f -name "kvh2xml.xml" 2>/dev/null)"; BEC="$(find $(pfind "etc") -maxdepth 1 -type f -name "backend_conf*.xml" 2>/dev/null)"; AGMD="$(find /system/lib /system/lib64 /vendor/lib /vendor/lib64 /odm/lib /odm/lib64 -maxdepth 1 -type f -name "libagmdevice.so" -print -quit 2>/dev/null)"; [ -z "$D_HAL" ] && { ACONF="$(find $(pfind "etc") -maxdepth 1 -type f -name "audio_configs*.xml" 2>/dev/null)"; RMA="$(find $(pfind "etc") -maxdepth 3 -type f -name "resourcemanager*.xml" 2>/dev/null)"; PWH="$(find $(pfind "etc") -maxdepth 1 -type f -name "powerhint*.xml" 2>/dev/null)"; APLIS="$(find $(pfind "etc") -maxdepth 1 -type f -name "audio_platform_info*.xml" 2>/dev/null)"; PERFLO="$(find /system/lib64 /vendor/lib64 /odm/lib64 -maxdepth 1 -type f -name "libqti-perfd-client.so" -print -quit 2>/dev/null)"; find $(pfind "lib*") -maxdepth 1 -type f -name "libdsmfeedback.so" -print -quit 2>/dev/null | grep -q . && DSMF_ACO=1; find $(pfind "lib*") -maxdepth 1 -type f -name "libsndmonitor.so" -print -quit 2>/dev/null | grep -q . && SNDM_ACO=1; }; [ -z "$D_LIBS" ] && { VL="$(find /vendor/lib/soundfx -maxdepth 1 -type f -name "libvolumelistener.so" -print -quit 2>/dev/null)"; VL64="$(find /vendor/lib64/soundfx -maxdepth 1 -type f -name "libvolumelistener.so" -print -quit 2>/dev/null)"; APAL="$(find /system/lib /vendor/lib -maxdepth 1 -type f -name "libar-pal.so" -print -quit 2>/dev/null)"; APAL64="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f -name "libar-pal.so" -print -quit 2>/dev/null)"; QHAL="$(find /vendor/lib64/hw -maxdepth 1 -type f -name "libaudiocorehal.qti.so" -print -quit 2>/dev/null)"; CMP64="$(find /system/lib64 -maxdepth 1 -type f -name "libcodec2_soft_mp3dec.so" -print -quit 2>/dev/null)"; FLA64="$(find /system/lib64 -maxdepth 1 -type f -name "libcodec2_soft_flacdec.so" -print -quit 2>/dev/null)"; SMP="$(find /vendor/lib -maxdepth 1 -type f -name "libstagefright_soft_mp3dec.so" -print -quit 2>/dev/null)"; BTBUN="$(find /vendor/lib64 -maxdepth 1 -type f -name "lib_bt_bundle.so" -print -quit 2>/dev/null)"; case "$A_QVOLARCH" in 32) VL_PROCEED=true ;; 64) VL64_PROCEED=true ;; *) case "$A_SFX" in 64) VL64_PROCEED=true ;; *) [ -n "$VL" ] && VL_PROCEED=true; [ -n "$VL64" ] && VL64_PROCEED=true ;; esac ;; esac; case "$A_QPHALARCH" in 32) PHAL_PROCEED=true ;; 64) PHAL64_PROCEED=true ;; *) [ -n "$PHAL" ] && PHAL_PROCEED=true; [ -n "$PHAL64" ] && PHAL64_PROCEED=true ;; esac; }; [ -z "$D_APOLICY" ] && AMCP="$(find $(pfind "etc") -maxdepth 3 -type f -name "audio_module_config_primary.xml" 2>/dev/null)"; [ -z "$D_HAL" ] && [ -n "$APLIS" ] && SND="$(tinymix cname)"; [ -s "$TMD" ] && eval "$(awk 'index($0, "SLIM_0_RX XTLoggingDisable"){print "XTL_TMD=1"} index($0, "HiFi Function"){print "HIF_TMD=1"} index($0, "RX_FIR Filter"){print "RXFIR_TMD=1"} index($0, "Compress Gapless Playback"){print "CGP_TMD=1"} index($0, "MultiMedia5_RX QOS Vote"){print "M5RX_TMD=1"} index($0, "PM_QOS Vote"){print "PCOS_TMD=1"} index($0, "VOTE Against Sleep"){print "VOAS_TMD=1"} index($0, "SLIM_2_RX SetCalMode"){print "S2RXSCM_TMD=1"} index($0, "SLIM_2_RX Format"){print "S2RXF_TMD=1"} index($0, "RX_CDC_DMA_5 RX Format"){print "RXDMAF_TMD=1"} index($0, "RX_RX0 Digital Volume"){print "RX0DV_TMD=1"} index($0, "HFP_SLIM7_UL_HL Switch"){print "S7UH_TMD=1"} index($0, "ASM Bit Width"){print "ASMBW_TMD=1"} index($0, "QUAT_MI2S_RX SampleRate"){print "QMIRXS_TMD=1"} index($0, "QUAT_MI2S_RX"){print "QMIRX_TMD=1"} index($0, "SLIM_2_RX SampleRate"){print "S2RXS_TMD=1"} index($0, "RX HPH Mode"){print "RHPH_TMD=1"} index($0, "COMP3 Switch"){print "CMP3S_TMD=1"} index($0, "COMP4 Switch"){print "CMP4S_TMD=1"} index($0, "LINEOUT1 Volume"){print "LO1V_TMD=1"} index($0, "RX INT4_2 NATIVE MUX"){print "I42NM_TMD=1"} index($0, "RX INT3 SEC MIX LO1 Switch"){print "I3SMLO1S_TMD=1"; a=1} index($0, "RX INT4 SEC MIX LO2 Switch"){b=1} index($0, "RX INT3_2 MUX"){print "RXI32M_TMD=1"; c=1} index($0, "RX INT4_2 MUX"){print "RXI42M_TMD=1"; d=1} index($0, "RX INT3_1 MIX1 INP0"){print "RXI31MI_TMD=1"} index($0, "RX INT4_1 MIX1 INP0"){print "RXI41MI_TMD=1"} index($0, "RX INT3_1 INTERP"){print "RXI31I_TMD=1"} index($0, "RX INT4_1 INTERP"){print "RXI41I_TMD=1"} index($0, "RX INT3_1 MIX1 INP1"){print "RXI31MI1=1"} index($0, "RX INT4_1 MIX1 INP1"){print "RXI41MI1=1"} index($0, "RX INT3_1 MIX1 INP2"){print "RXI31MI2=1"} index($0, "RX INT4_1 MIX1 INP2"){print "RXI41MI2=1"} index($0, "RX INT3_1 MIX1 INP3"){print "RXI31MI3=1"} index($0, "RX INT4_1 MIX1 INP3"){print "RXI41MI3=1"} index($0, "IIR0 INP1 MUX"){print "III1M_TMD=1"} index($0, "IIR0 INP2 MUX"){print "III2M_TMD=1"} index($0, "IIR0 INP3 MUX"){print "III3M_TMD=1"} /Compress Playback (8|15|28|29|30|31|32|41) Volume/{print "CPV_TMD=1"} /IIR0.* INP/{i0=1} /IIR1.* INP/{i1=1} /IIR2.* INP/{i2=1} END{if (a && b && c && d) print "LINO_TMD=1"; if (i0 && i1) print "IIR=IIR0\nIIR2=IIR1"; else if (i1 && i2) print "IIR=IIR1\nIIR2=IIR2"}' "$TMD")"; }; [ -n "$TENZ" ] && { TPC="$(find $(pfind "etc")  -maxdepth 3 -type f -name "audio_platform_configuration.xml" 2>/dev/null)"; TCC="$(find $(pfind "etc")  -maxdepth 3 -type f -name "tuning_constraints_combination.xml" 2>/dev/null)"; TAOCF="$(find /vendor/lib64 -maxdepth 1 -type f -name "aoc_aconfig_flags_c_lib.so" -print -quit 2>/dev/null)"; TAFH3="$(find /vendor/lib64 -maxdepth 1 -type f -name "libAlgFx_HiFi3z.so" -print -quit 2>/dev/null)"; }; [ -n "$MTK" ] && { MIXA="$(find $(pfind "etc")  -maxdepth 3 -type f -name "*audio_device*.xml" 2>/dev/null)"; MPDRC="$(find $(pfind "etc")  -maxdepth 2 -type f -name "PlaybackDRC_AudioParam.xml" 2>/dev/null)"; MPLAT="$(find $(pfind "etc")  -maxdepth 1 -type f -name "audio_em.xml" 2>/dev/null)"; MAUP="$(find $(pfind "etc")  -maxdepth 2 -type f -name "AudioParamOptions*.xml" 2>/dev/null)"; }; [ -n "$EXY" ] && { SAPA="$(find $(pfind "etc")  -maxdepth 1 -type f -name "*sapa_feature*.xml" 2>/dev/null)"; MIXG="$(find $(pfind "etc")  -maxdepth 1 -type f -name "*mixer_gains*.xml" 2>/dev/null)"; }; [ "$OEM" = "Oneplus" ] && { OMD="$(find $(pfind "etc")  -maxdepth 2 -type f \( -name "Multimedia_Daemon_Ext*.xml" -o -name "Multimedia_Daemon_List*.xml" \) 2>/dev/null)"; OAF="$(find $(pfind "etc")  -maxdepth 2 -type f -name "oplus_audio_features.xml" -print -quit 2>/dev/null)"; }; [ "$OEM" = "Xiaomi" ] && { MIR="$(find /vendor/lib -maxdepth 1 -type f -name "libresampler.so" -print -quit 2>/dev/null)"; MIR64="$(find /vendor/lib64 -maxdepth 1 -type f -name "libresampler.so" -print -quit 2>/dev/null)"; }; [ "$OEM" = "Sony" ] && { SDS="$(find /vendor/lib -maxdepth 1 -type f -name "libsonydseehxwrapper.so" -print -quit 2>/dev/null)"; SDS64="$(find /vendor/lib64 -maxdepth 1 -type f -name "libsonydseehxwrapper.so" -print -quit 2>/dev/null)"; }; [ "$OEM" = "Samsung" ] && { SSTP="$(find $(pfind "etc")  -maxdepth 1 -type f -name "stage_policy.conf" 2>/dev/null)"; SSB20="$(find /system/lib64 /vendor/lib64 -maxdepth 1 -type f -name "lib_SoundBooster_ver2060.so" -print -quit 2>/dev/null)"; }; { SDAT="$(find /data/app -maxdepth 4 -type f \( -name "libumeng-spy.so" -o -name "libweibosdkcore.so" -o -name "libwind.so" \) 2>/dev/null)"; FII="$(find /data/app -maxdepth 4 -type f -name "libhello-jni.so" -print -quit 2>/dev/null)"; FII2="$(find /data/app -maxdepth 4 -type f -name "libeqLib.so" -print -quit 2>/dev/null)"; UPP="$(find /data/app -maxdepth 4 -type f -name "libswresample-3.3.100.so" -print -quit 2>/dev/null)"; APPM="$(find /data/app -maxdepth 4 -type f -name "libicudata_sv_apple.so" -print -quit 2>/dev/null)"; POW="$(find /data/app -maxdepth 4 -type f -name "libffmpeg_neon.so" -print -quit 2>/dev/null)"; POW2="$(find /data/app -maxdepth 4 -type f -name "libpowerampcore.so" -print -quit 2>/dev/null)"; LUSB="$(find /data/app -maxdepth 4 -type f \( -name "libauusb.so" -o -name "libUsbAudio.so" -o -name "libusb.so" \) 2>/dev/null)"; }
  [ -z "$D_LIBS" ] && [ -n "$APS64_PROCEED" ] && [ -n "$U_AINUV2" ] && {
    for OFILE in ${ASRV}; do 
      nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; patchelf --add-needed libnorgothrond.so "$FILE"; grep -a -q -s "libnorgothrond.so" "$FILE" && export U_AINUV2_PROCEED=1 || export U_AINUV2_PROCEED=
    done
  }
  ui_print " "; ui_print " "; ui_print "- Installing [$MODNAME $MODVER]"; [ -n "$SOC_PLAT" ] && { ui_print "  on SDK$API $SOCP/$SOC_PLAT $OEM device"; } || { ui_print "  on SDK$API $SOCP $OEM device"; }; sleep 1
else
  set_perm_recursive "$VALI"/tools/arm64 0 0 0755 0755; chmod +x "$VALI"/tools/arm64/*; [ -f "$AUO" ] && UVER=$(grep_prop UVER $AUO); ui_print " "; ui_print " - Reading UserOptions"; process_uo; sleep 0.5; ui_print " "; ui_print " "; ui_print "- Installing [$MODNAME $MODVER] to AML"
fi
if [ "$AML" = "true" ]; then
  [ -z "$D_APOLICY" ] && . "$MODPATH"/files/helluin.sh; . "$MODPATH"/files/laurelin.sh
else
  [ -z "$D_APOLICY" ] && . "$MODPATH"/common/helluin.sh; . "$MODPATH"/common/laurelin.sh
fi
if [ "$AML" = "false" ]; then
  . "$MODPATH"/common/earendil.sh
  if [ -n "$U_VCRE" ]; then
    for OFILE in ${DVT}; do
      nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; set +x; p_start=-6000; p_end=-1100; curve=""; i=0; [ -n "$U_VSTP" ] && index=$U_VSTP || index=15
        while [ $i -lt "$index" ]; do
          percent=$(awk "BEGIN {print int(1 + $i * 99 / ($index - 1) + 0.5)}")
          if [ $i -eq 0 ]; then
            p_int=$p_start
          elif [ $i -eq $((index - 1)) ]; then
            p_int=$p_end
          else
            case "$U_VCRE" in "log") c_ind=$(awk "BEGIN {print $p_start + ($p_end - $p_start) * (log(1 + $percent / 10) / log(11))}") ;; "lin") c_ind=$(awk "BEGIN {print p_start + (p_end - p_start) * (percent / 100)}") ;; "cub") c_ind=$(awk "BEGIN {print $p_start + ($p_end - $p_start) * (($percent / 100) ^ 0.4)}") ;; esac; p_int=$(awk "BEGIN {print int($c_ind + 0.5)}")
          fi
          [ -z "$curve" ] && curve="        <point>$percent,$p_int</point>" || curve="$curve\n        <point>$percent,$p_int</point>"; i=$((i + 1))
        done
        echo -e "        <!-- SILMARIL $index STEPS ATTENUATION CURVE -->\n$curve" > "$curveout"; set -x
      case "$(basename "${FILE}")" in
        default_volume_tables.xml | audio_policy_engine_default_stream_volumes.xml)
          if ! grep -q '<point>\([1-9][0-9]\{2,\}\|10[1-9]\|1[1-9][0-9]\)</point>' "$FILE"; then
            format_file "$FILE"
            for name in "DEFAULT_MEDIA_VOLUME_CURVE" "DEFAULT_DEVICE_CATEGORY_HEADSET_VOLUME_CURVE" "DEFAULT_DEVICE_CATEGORY_EXT_MEDIA_VOLUME_CURVE" "DEFAULT_MEDIA_VOLUME_CURVE_A2DP"; do
              awk -v insert_file="$VALI/vc.xml" -v name="$name" 'index($0, "<reference name=\"" name "\">") { print; in_block = 1; while ((getline line < insert_file) > 0) print line; close(insert_file); next } (index($0, "</reference>") && in_block) { print; in_block = 0; next } !in_block' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
            done
            if [ -n "$U_ESTV" ]; then
              for CAT in "DEFAULT_DEVICE_CATEGORY_SPEAKER_VOLUME_CURVE" "DEFAULT_DEVICE_CATEGORY_EARPIECE_VOLUME_CURVE"; do
                awk -v insert_file="$VALI/svc.xml" -v cat="$CAT" 'index($0, "<reference name=\"" cat "\">") { print; in_block = 1; while ((getline line < insert_file) > 0) print line; close(insert_file); next } (index($0, "</reference>") && in_block) { print; in_block = 0; next } !in_block' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
              done
            fi
          fi
        ;;
        audio_policy_volumes.xml)
          if ! grep -q '<point>\([1-9][0-9]\{2,\}\|10[1-9]\|1[1-9][0-9]\)</point>' "$FILE"; then
            format_file "$FILE"; awk -v insert_file="$VALI/vc.xml" '/<reference name="HEADSET_SYSTEM_VOLUME_CURVE">/ {print; in_block=1; while ((getline line < insert_file) > 0) print line; next} /<\/reference>/ {print; in_block=0; next} !in_block {print}' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"; names="$(grep -E -o 'DEVICE_CATEGORY_(A2DP|HEADSET|HEADSET_nonEU|USB_HEADSET|BLUETOOTH)' "$FILE" | sort -u)"
            for strm in "AUDIO_STREAM_SYSTEM" "AUDIO_STREAM_MUSIC" "AUDIO_STREAM_BLUETOOTH_SCO"; do
              for name in ${names}; do
                sed -i "/<volume stream=\"$strm\" deviceCategory=\"$name\">/,/<\/volume>/d; /<volumes>/a\  <volume stream=\"$strm\" deviceCategory=\"$name\" ref=\"DEFAULT_DEVICE_CATEGORY_SPEAKER_VOLUME_CURVE\"/>" "$FILE"
              done
            done
            unset names
            if [ -n "$U_ESTV" ]; then
              for strm in "AUDIO_STREAM_SYSTEM" "AUDIO_STREAM_MUSIC"; do
                for name in "DEFAULT_DEVICE_CATEGORY_SPEAKER_VOLUME_CURVE" "DEFAULT_DEVICE_CATEGORY_EARPIECE_VOLUME_CURVE"; do
                  sed -i "/<volume stream=\"$strm\" deviceCategory=\"$name\">/,/<\/volume>/d; /<volumes>/a\  <volume stream=\"$strm\" deviceCategory=\"$name\" ref=\"DEFAULT_DEVICE_CATEGORY_SPEAKER_VOLUME_CURVE\"/>" "$FILE"
                done
              done
            fi
          fi
        ;;
        audio_policy_engine_stream_volumes.xml)
          if ! grep -q '<point>\([1-9][0-9]\{2,\}\|10[1-9]\|1[1-9][0-9]\)</point>' "$FILE"; then
            format_file "$FILE"; [ -n "$U_VSTP" ] && sed -i -e "/<volumeGroup>/,/<\/volumeGroup>/ { /<name>music<\/name>/,/<\/volumeGroup>/ { /<indexMax>/ { s|<indexMax>[^<]*</indexMax>|<indexMax>$U_VSTP</indexMax>|; } } }" "$FILE"; names="$(grep -E -o 'DEVICE_CATEGORY_(HEADSET|HEADSET_CE|HEADSET_SPATIALIZER|HEADSET_SPATIALIZER_CE|USB|USB_CE|USB_SPATIALIZER|USB_SPATIALIZER_CE|A2DP|A2DP_CE|A2DP_SPATIALIZER|A2DP_SPATIALIZER_CE)' "$FILE" | sort -u)"
            for name in ${names}; do
              sed -i -e "/<volumeGroup>/,/<\/volumeGroup>/ { /<name>music<\/name>/,/<\/volumeGroup>/ { /<volume deviceCategory=\"$name\">/,/<\/volume>/ { /<volume deviceCategory=\"$name\">/!d; s/<volume deviceCategory=\"$name\">/<volume deviceCategory=\"$name\" ref=\"DEFAULT_MEDIA_VOLUME_CURVE\"\/>/; } } }" "$FILE"
            done
            unset names
            if [ -n "$U_ESTV" ]; then
              for name in "DEFAULT_DEVICE_CATEGORY_SPEAKER_VOLUME_CURVE" "DEFAULT_DEVICE_CATEGORY_EARPIECE_VOLUME_CURVE"; do
                sed -i -e "/<volumeGroup>/,/<\/volumeGroup>/ { /<name>music<\/name>/,/<\/volumeGroup>/ { /<volume deviceCategory=\"$name\">/,/<\/volume>/ { /<volume deviceCategory=\"$name\">/!d; s/<volume deviceCategory=\"$name\">/<volume deviceCategory=\"$name\" ref=\"DEFAULT_DEVICE_CATEGORY_SPEAKER_VOLUME_CURVE\"\/>/; } } }" "$FILE"
              done
            fi
          fi
        ;;
      esac
    done
    purge
  fi
  if [ -n "$QCP" ]; then
    if [ -n "$APLIS" ] && [ -z "$D_HAL" ]; then
      ui_print " "; ui_print " - Patching HAL platform interface"
      for OFILE in ${APLIS}; do
        ( nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"; awk -v insert_file="$VALI/db.xml" '/<gain_db_to_level_mapping>/ { print; in_block = 1; while ((getline line < insert_file) > 0) print line; close(insert_file); next } /<\/gain_db_to_level_mapping>/ { print; in_block = 0; next } !in_block' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"; case "$Q_CSMPL" in "KHZ_352P8") APLIS_SR=352800 ;; "KHZ_384") APLIS_SR=384000 ;; *) APLIS_SR=192000 ;; esac; case "$Q_CBIT" in "S16_LE") APLIS_FMT="16" ;; "S24_3LE"|"S24_LE") APLIS_FMT="24" ;; "S32_LE") APLIS_FMT=32 ;; *) APLIS_FMT=16 ;; esac
          for i in 69936 69937 69940 69941 69942 69943; do
            awk -v fmt="$APLIS_FMT" -v id="$i" -v rate="$APLIS_SR" 'BEGIN{in_section=0;found_app=0;found_apptypes=0}/<audio_platform_info>/{in_section=1;found_app=0;found_apptypes=0}/<app_types>/{found_apptypes=1}in_section&&/<app uc_type="PCM_PLAYBACK" mode="default"/&&$0~("id=\""id"\""){found_app=1;sub(/bit_width="[^"]*"/,"bit_width=\""fmt"\"");sub(/max_rate="[^"]*"/,"max_rate=\""rate"\"")}in_section&&/<\/app_types>/&&!found_app&&found_apptypes{print"    <app uc_type=\"PCM_PLAYBACK\" mode=\"default\" bit_width=\""fmt"\" id=\""id"\" max_rate=\""rate"\" />"}in_section&&/<\/audio_platform_info>/&&!found_apptypes{print"  <app_types>";print"    <app uc_type=\"PCM_PLAYBACK\" mode=\"default\" bit_width=\""fmt"\" id=\""id"\" max_rate=\""rate"\" />";print"  </app_types>"}{print}/<\/audio_platform_info>/{in_section=0}' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
          done )
      done
      purge; APLIS_NESTED="$(find "$MODPATH" -type f -name "audio_platform_info*.xml")"
      for FILE in ${APLIS_NESTED}; do
        ( case "$Q_DSPOD" in "disable"|"") grep -q "native_audio_mode" "$FILE" && patch_xml -u "$FILE" '/audio_platform_info/config_params/param[@key="native_audio_mode"]' "multiple_mix_codec" ;; "enable") grep -q "native_audio_mode" "$FILE" && patch_xml -u "$FILE" '/audio_platform_info/config_params/param[@key="native_audio_mode"]' "multiple_mix_dsp" ;; esac; grep -q "true_32_bit" "$FILE" && patch_xml -u "$FILE" '/audio_platform_info/config_params/param[@key="true_32_bit"]' "true"; grep -q "hifi_filter" "$FILE" && patch_xml -u "$FILE" '/audio_platform_info/config_params/param[@key="hifi_filter"]' "false"; grep -q "usb_sidetone_gain" "$FILE" && patch_xml -u "$FILE" '/audio_platform_info/config_params/param[@key="usb_sidetone_gain"]' "0"; grep -q "enable_hp_impedance_match" "$FILE" && patch_xml -u "$FILE" '/audio_platform_info/config_params/param[@key="enable_hp_impedance_match"]' "false"; patch_xml -d "$FILE" '/audio_platform_info/config_params/param[@key="hp_impedance_match_threshold"]' ".*"; grep -q "oplus_power_analysis_enable" "$FILE" && patch_xml -u "$FILE" '/audio_platform_info/config_params/param[@key="oplus_power_analysis_enable"]' "disable"; patch_xml -s "$FILE" '/audio_platform_info/config_params/param[@key="audio.nat.codec.enabled"]' "true"; plval="14, 0x40400000, 0x1, 0x40C00000, 0x1, 0x41404100, 0x1, 0x41440100, 0xc, 0x4300C000, 0x5a, 0x43004000, 0xa, 0x41808000, 0xa"
          if grep -q 'perf_lock_opts' "$FILE"; then
            ! grep -q 'perf_lock_opts.*0x101.*' "$FILE" && patch_xml -u "$FILE" '/audio_platform_info/config_params/param[@key="perf_lock_opts"]' "$plval"
          elif [ -n "$PLOPT_PHAL64" ] || [ -n "$PWH" ]; then
            patch_xml -s "$FILE" '/audio_platform_info/config_params/param[@key="perf_lock_opts"]' "$plval"
          fi
          ! grep -q 'snd_card_name' "$FILE" && [ -n "$SND" ] && patch_xml -s "$FILE" '/audio_platform_info/config_params/param[@key="snd_card_name"]' "$SND"; [ -n "$HIFP_PHAL64" ] && ! grep -q 'USECASE_AUDIO_PLAYBACK_HIFI' "$FILE" && ! grep -q "type=\"out\" id=\"1\"" "$FILE" && patch_xml -s "$FILE" "/pcm_ids/usecase[@name=\"USECASE_AUDIO_PLAYBACK_HIFI\"]" "type=out" "id=1"
          if [ -n "$Q_CBIT_PROCEED" ] || [ -n "$Q_HDSPBW" ]; then
            names="$(grep -E 'SND_DEVICE_OUT_(ANC_(FB_)?HEADSET|BUS_MEDIA|BT_A2DP(_AUDIO_PLAYBACK_EFFECT)?|HDMI|HEADPHONES(_AUDIO_PLAYBACK_(EFFECT|TMGP)|_AND_BT_A2DP|_DOLBY|_DSD|_HIFI_FILTER|_HIGH_IMP|_44_1)?|GAME_HEADPHONES|USB_(HEADSET|HEADPHONES)|LINE|SPEAKER_AND_(ANC_(FB_)?HEADSET|HEADPHONES(_EXTERNAL_[12]|_HIFI_FILTER)?|USB_HEADSET|LINE))|SND_DEVICE_LGE_OUT_(SPEAKER_AND_HEADPHONES(_DAC(_ADVANCED|_AUX)?|_ADVANCED|_AUX)|HEADPHONES(_(ADVANCED|AUX)(_44_1)?|_HIFI_DAC(_44_1(_ADVANCED)?|_ADVANCED|_AUX|_HIFI_DACDOP(_ADVANCED|_AUX)?)?)|HEADPHONE_24BIT(_ADVANCED|_AUX)?)' -o "$FILE" | grep -vE '[">]|name=' | sort -u)"; case "$Q_CBIT" in "S16_LE") APLIS_FMT="16" ;; "S24_3LE"|"S24_LE") APLIS_FMT="24" ;; "S32_LE") APLIS_FMT=32 ;; *) APLIS_FMT=16 ;; esac
            for name in $names; do
              [ -z "$name" ] && continue
              if [ -n "$Q_HDSPBW" ]; then
                patch_xml -s "$FILE" "/audio_platform_info/bit_width_configs/device[@name=\"$name\"]" "bit_width=$Q_HDSPBW"
              else
                patch_xml -s "$FILE" "/audio_platform_info/bit_width_configs/device[@name=\"$name\"]" "bit_width=$APLIS_FMT"
              fi
            done
            unset names
          fi )
      done
      purge
    fi
    if [ -n "$ACONF" ] && [ -z "$D_HAL" ]; then
      ui_print " "; ui_print " - Patching HAL audioconfig interface"
      for OFILE in ${ACONF}; do
        ( nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"; patch_xml -s "$FILE" '/configs/property[@name="vendor.audio.hal.output.suspend.supported"]' "true"; patch_xml -s "$FILE" '/configs/property[@name="vendor.audio.hal.dynamic.qos.config.supported"]' "true"; confp="persist.vendor.audio.sva.conc.enabled persist.vendor.audio.va_concurrency_enabled vendor.audio.feature.hwdep_cal.enable vendor.audio.volume.headset.gain.depcal"; [ -n "$U_APDBR" ] && confp="audio.deep_buffer.media use_deep_buffer_as_primary_output $confp"
          for name in $confp; do
            patch_xml -s "$FILE" "/configs/property[@name=\"$name\"]" "false"
          done
          for name in "hifi_audio_enabled" "kpi_optimize_enabled"; do
            patch_xml -s "$FILE" "/configs/flag[@name=\"$name\"]" "true"
          done
          conff="battery_listener_enabled fm_power_opt audiosphere_enabled extn_resampler ext_hw_plugin_enabled hwdep_cal_enabled"; [ -n "$U_APDBR" ] && conff="keep_alive_enabled $conff"
          for name in $conff; do
            grep -q "$name" "$FILE" && patch_xml -u "$FILE" "/configs/flag[@name=\"$name\"]" "false"
          done
          [ -n "$U_BTDAO" ] && val=true || val=false; [ -n "$val" ] && grep -q "a2dp_offload_enabled" "$FILE" && patch_xml -u "$FILE" '/configs/property[@name="a2dp_offload_enabled"]' "$val" && unset val; [ -n "$DSMF_ACO" ] && val=true || val=false; [ -n "$val" ] && grep -q "dsm_feedback_enabled" "$FILE" && patch_xml -u "$FILE" '/configs/property[@name="dsm_feedback_enabled"]' "$val" && unset val; [ -n "$SNDM_ACO" ] && [ "$Q_DSPOD" = "enable" ] && val=true || val=false; [ -n "$val" ] && grep -q "snd_monitor_enabled" "$FILE" && patch_xml -u "$FILE" '/configs/property[@name="snd_monitor_enabled"]' "$val" && unset val; [ -n "$Q_HDSPBW" ] && patch_xml -s "$FILE" '/configs/property[@name="persist.vendor.audio_hal.dsp_bit_width_enforce_mode"]' "$Q_HDSPBW"; [ -n "$Q_MBDRC" ] && patch_xml -s "$FILE" '/configs/property[@name="vendor.audio.vol_based_mbdrc.enabled"]' "false"
          if [ "$Q_DSPOD" = "disable" ]; then
            grep -q "audio.offload.disable" "$FILE" && patch_xml -u "$FILE" '/configs/property[@name="audio.offload.disable"]' "true"
            for name in "afe_proxy_enabled" "audio_extn_formats_enabled" "hdmi_passthrough_enabled" "ext_qdsp_enabled" "compress_metadata_needed" "aac_adts_offload_enabled" "alac_offload_enabled" "ape_offload_enabled" "qti_flac_decoder" "vorbis_offload_enabled" "wma_offload_enabled" "flac_offload_enabled" "pcm_offload_enabled_16" "pcm_offload_enabled_24" "usb_offload_enabled" "usb_offload_burst_mode"; do
              grep -q "$name" "$FILE" && patch_xml -u "$FILE" "/configs/flag[@name=\"$name\"]" "false"
            done
            for name in "vendor.audio.offload.track.enable" "vendor.audio.offload.multiple.enabled" "vendor.audio.av.streaming.offload.enable"; do
              grep -q "$name" "$FILE" && patch_xml -u "$FILE" "/configs/property[@name=\"$name\"]" "false"
            done
            patch_xml -s "$FILE" "/configs/property[@name=\"persist.vendor.audio.c2.dma.conc.enabled\"]" "true"
          elif [ "$Q_DSPOD" = "enable" ]; then
            grep -q "audio.offload.disable" "$FILE" && patch_xml -u "$FILE" '/configs/property[@name="audio.offload.disable"]' "false"
            for name in "afe_proxy_enabled" "audio_extn_formats_enabled" "hdmi_passthrough_enabled" "ext_qdsp_enabled" "compress_metadata_needed" "aac_adts_offload_enabled" "alac_offload_enabled" "ape_offload_enabled" "qti_flac_decoder" "vorbis_offload_enabled" "wma_offload_enabled" "flac_offload_enabled" "pcm_offload_enabled_16" "pcm_offload_enabled_24" "usb_offload_enabled" "usb_offload_burst_mode"; do
              grep -q "$name" "$FILE" && patch_xml -u "$FILE" "/configs/flag[@name=\"$name\"]" "true"
            done
            for name in "vendor.audio.offload.track.enable" "vendor.audio.offload.multiple.enabled" "vendor.audio.av.streaming.offload.enable"; do
              grep -q "$name" "$FILE" && patch_xml -u "$FILE" "/configs/property[@name=\"$name\"]" "true"
            done
            patch_xml -s "$FILE" "/configs/property[@name=\"persist.vendor.audio.c2.dma.conc.enabled\"]" "false"
          fi )
      done
      purge
    fi
    if [ -n "$RMA" ] && [ -z "$D_HAL" ]; then
      ui_print " "; ui_print " - Patching ARE APM interface"
      for OFILE in ${RMA}; do
        ( nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"; awk -v insert_file="$VALI/db.xml" '/<gain_db_to_level_mapping>/ { print; in_block = 1; while ((getline line < insert_file) > 0) print line; close(insert_file); next } /<\/gain_db_to_level_mapping>/ { print; in_block = 0; next } !in_block' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"; plval="0x40400000, 0x1, 0x40C00000, 0x1, 0x41404100, 0x1, 0x41440100, 0xc, 0x4300C000, 0x5a, 0x43004000, 0xa, 0x41808000, 0xa"
          if grep -q '<perf_lock' "$FILE"; then
            awk -v pv="$plval" '/<perf_lock library="libqti-perfd-client.so"/{sub(/config="[^"]*"/,"config=\""pv"\"")}1' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
          elif [ -n "$PERFLO" ]; then
            awk -v pv="$plval" '/<group_device_cfg>/{print "    <perf_lock library=\"libqti-perfd-client.so\" config=\""pv"\" />"}1' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
          fi
          for strm in "PAL_STREAM_COMPRESSED" "PAL_STREAM_PCM_OFFLOAD" "PAL_STREAM_RAW" "PAL_STREAM_GENERIC" "PAL_STREAM_DEEP_BUFFER"; do
            sed -ri "/<\/lpm_supported_streams>/i \            <lpm_supported_stream>$strm</lpm_supported_stream>" "$FILE"
          done
          if [ -n "$Q_CSMPL_PROCEED" ]; then
            case "$Q_CSMPL" in "KHZ_44P1") RMA_RS=44100 ;; "KHZ_48") RMA_RS=48000 ;; "KHZ_88P2") RMA_RS=88200 ;; "KHZ_96") RMA_RS=96000 ;; "KHZ_176P4") RMA_RS=176400 ;; "KHZ_192") RMA_RS=192000 ;; "KHZ_352P8") RMA_RS=352800 ;; "KHZ_384") RMA_RS=384000 ;; esac
            for name in "PAL_DEVICE_OUT_WIRED_HEADPHONE" "PAL_DEVICE_OUT_WIRED_HEADSET" "PAL_DEVICE_OUT_USB_DEVICE" "PAL_DEVICE_OUT_USB_HEADSET" "PAL_DEVICE_OUT_LINE" "PAL_DEVICE_OUT_AUX_LINE"; do
              sed -ri "/<out-device>/,/<\/out-device>/ { /<id>$name<\/id>/,/<snd_device_name>.*<\/snd_device_name>/ { /<samplerate>/d; s/( *)(<snd_device_name>)/\1<samplerate>$RMA_RS<\/samplerate>\n\1\2/; } }" "$FILE"; case "$Q_CSMPL" in "KHZ_44P1"|"KHZ_88P2"|"KHZ_176P4"|"KHZ_352P8") sed -ri "/<out-device>/,/<\/out-device>/ { /<id>$name<\/id>/,/<snd_device_name>.*<\/snd_device_name>/ { /<fractional_sr>/d; s/( *)(<snd_device_name>)/\1<fractional_sr>1<\/fractional_sr>\n\1\2/; } }" "$FILE" ;; *) sed -ri "/<out-device>/,/<\/out-device>/ { /<id>$name<\/id>/,/<snd_device_name>.*<\/snd_device_name>/ { /<fractional_sr>/d; s/( *)(<snd_device_name>)/\1<fractional_sr>0<\/fractional_sr>\n\1\2/; } }" "$FILE" ;; esac
            done
          fi
          if [ -n "$Q_CBIT_PROCEED" ]; then
            case "$Q_CBIT" in "S16_LE") RMA_BIT=16 RMA_FMT=PAL_AUDIO_FMT_PCM_S16_LE ;; "S24_LE") RMA_BIT=24 RMA_FMT=PAL_AUDIO_FMT_PCM_S24_LE ;; "S24_3LE") RMA_BIT=24 RMA_FMT=PAL_AUDIO_FMT_PCM_S24_3LE ;; "S32_LE") RMA_BIT=32 RMA_FMT=PAL_AUDIO_FMT_PCM_S32_LE ;; esac
            for name in "PAL_DEVICE_OUT_WIRED_HEADPHONE" "PAL_DEVICE_OUT_WIRED_HEADSET" "PAL_DEVICE_OUT_USB_DEVICE" "PAL_DEVICE_OUT_USB_HEADSET" "PAL_DEVICE_OUT_LINE" "PAL_DEVICE_OUT_AUX_LINE"; do
              sed -ri "/<out-device>/,/<\/out-device>/ { /<id>$name<\/id>/,/<snd_device_name>.*<\/snd_device_name>/ { /<bit_width>/d; s/( *)(<snd_device_name>)/\1<bit_width>$RMA_BIT<\/bit_width>\n\1<supported_bit_format>$RMA_FMT<\/supported_bit_format>\n\1\2/; } }" "$FILE"
            done
          fi
          if [ -n "$Q_BTCSMPL_PROCEED" ]; then
            case $Q_BTCSMPL in "KHZ_44P1") RMA_QBS=44100 ;; "KHZ_48") RMA_QBS=48000 ;; "KHZ_96") RMA_QBS=96000 ;; esac
            for name in "PAL_DEVICE_OUT_BLUETOOTH_A2DP" "PAL_DEVICE_OUT_BLUETOOTH_BLE" "PAL_DEVICE_OUT_BLUETOOTH_BLE_BROADCAST"; do
              sed -ri "/<out-device>/,/<\/out-device>/ { /<id>$name<\/id>/,/<snd_device_name>.*<\/snd_device_name>/ { /<samplerate>/d; s/( *)(<snd_device_name>)/\1<samplerate>$RMA_QBS<\/samplerate>\n\1\2/; } }" "$FILE"
            done
          fi )
      done
      purge; RMA_NESTED="$(find "$MODPATH" -type f -name "resourcemanager*.xml")"
      for FILE in ${RMA_NESTED}; do
        patch_xml -s "$FILE" '/resource_manager_info/config_params/param[@key="audio.nat.codec.enabled"]' "true"; patch_xml -s "$FILE" '/resource_manager_info/config_params/param[@key="UHQA"]' "true"
        case "$Q_DSPOD" in
          "disable"|"") grep -q "native_audio_mode" "$FILE" && patch_xml -u "$FILE" '/resource_manager_info/config_params/param[@key="native_audio_mode"]' "multiple_mix_codec" ;; "enable") grep -q "native_audio_mode" "$FILE" && patch_xml -u "$FILE" '/resource_manager_info/config_params/param[@key="native_audio_mode"]' "multiple_mix_dsp" ;;
        esac
        grep -q "hifi_filter" "$FILE" && patch_xml -u "$FILE" '/resource_manager_info/config_params/param[@key="hifi_filter"]' "false"; grep -q "logging_level" "$FILE" && patch_xml -u "$FILE" '/resource_manager_info/config_params/param[@key="logging_level"]' "0"; grep -q "upd_set_custom_gain" "$FILE" && patch_xml -u "$FILE" '/resource_manager_info/config_params/param[@key="upd_set_custom_gain"]' "false"; grep -q "spkr_xmax_tmax_logging_enable" "$FILE" && patch_xml -u "$FILE" '/resource_manager_info/config_params/param[@key="spkr_xmax_tmax_logging_enable"]' "false"; grep -q "oplus_ear_protection_enable" "$FILE" && patch_xml -u "$FILE" '/resource_manager_info/config_params/param[@key="oplus_ear_protection_enable"]' "false"
      done
      purge
    fi
    if [ -n "$UKV" ]; then
      if [ -n "$Q_CSMPL_PROCEED" ] || [ -n "$Q_CBIT_PROCEED" ] || [ -n "$U_APDBR" ] || [ -n "$Q_MBDRC" ]; then
        ui_print " "; ui_print " - Patching ARE AGM interface"
        for OFILE in ${UKV}; do
          nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"
          if [ -n "$Q_CSMPL_PROCEED" ]; then
            case "$Q_CSMPL" in "KHZ_44P1") UKV_RS=0xac44 ;; "KHZ_48") UKV_RS=0xbb80 ;; "KHZ_96") UKV_RS=0x17700 ;; "KHZ_192") UKV_RS=0x2ee00 ;; "KHZ_384") UKV_RS=0x5dc00 ;; esac
            for ID in "PAL_DEVICE_OUT_AUX_DIGITAL,PAL_DEVICE_OUT_AUX_DIGITAL_1,PAL_DEVICE_OUT_HDMI" "PAL_DEVICE_OUT_WIRED_HEADSET,PAL_DEVICE_OUT_WIRED_HEADPHONE" "PAL_DEVICE_OUT_USB_HEADSET,PAL_DEVICE_OUT_USB_DEVICE"; do
              for STREAM in "PAL_STREAM_DEEP_BUFFER,PAL_STREAM_PCM_OFFLOAD,PAL_STREAM_COMPRESSED,PAL_STREAM_LOW_LATENCY,PAL_STREAM_GENERIC" "PAL_STREAM_DEEP_BUFFER,PAL_STREAM_PCM_OFFLOAD,PAL_STREAM_COMPRESSED,PAL_STREAM_LOW_LATENCY,PAL_STREAM_GENERIC,PAL_STREAM_SPATIAL_AUDIO" "PAL_STREAM_RAW"; do
                awk -v id="$ID" -v stream="$STREAM" -v rs="$UKV_RS" 'BEGIN{d=0;k=0}/<devicepp id="[^"]*"/ {if($0~("<devicepp id=\"" id "\"")) d=1} /<\/devicepp>/ {d=0; k=0} /<keys_and_values StreamType="[^"]*"/ {if(d && $0~("StreamType=\"" stream "\"")) k=1} /<\/keys_and_values>/ {if(d && k){k=0; sub(/^[ \t]*/, "&    <graph_kv key=\"0xa5000000\" value=\"" rs "\"/>\n&")}} {print}' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
              done
            done
          fi
          if [ -n "$Q_CBIT_PROCEED" ]; then
            case "$Q_CBIT" in "S16_LE") UKV_BIT=0x10 ;; "S24_LE" | "S24_3LE") UKV_BIT=0x18 ;; "S32_LE") UKV_BIT=0x20 ;; esac
            for ID in "PAL_DEVICE_OUT_AUX_DIGITAL,PAL_DEVICE_OUT_AUX_DIGITAL_1,PAL_DEVICE_OUT_HDMI" "PAL_DEVICE_OUT_WIRED_HEADSET,PAL_DEVICE_OUT_WIRED_HEADPHONE" "PAL_DEVICE_OUT_USB_HEADSET,PAL_DEVICE_OUT_USB_DEVICE"; do
              for STREAM in "PAL_STREAM_DEEP_BUFFER,PAL_STREAM_PCM_OFFLOAD,PAL_STREAM_COMPRESSED,PAL_STREAM_LOW_LATENCY,PAL_STREAM_GENERIC" "PAL_STREAM_DEEP_BUFFER,PAL_STREAM_PCM_OFFLOAD,PAL_STREAM_COMPRESSED,PAL_STREAM_LOW_LATENCY,PAL_STREAM_GENERIC,PAL_STREAM_SPATIAL_AUDIO" "PAL_STREAM_RAW"; do
                awk -v id="$ID" -v stream="$STREAM" -v bw="$UKV_BIT" 'BEGIN{d=0;k=0}/<devicepp id="[^"]*"/ {if($0~("<devicepp id=\"" id "\"")) d=1} /<\/devicepp>/ {d=0; k=0} /<keys_and_values StreamType="[^"]*"/ {if(d && $0~("StreamType=\"" stream "\"")) k=1} /<\/keys_and_values>/ {if(d && k){k=0; sub(/^[ \t]*/, "&    <graph_kv key=\"0xa6000000\" value=\"" bw "\"/>\n&")}} {print}' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
              done
            done
          fi
          [ -n "$U_APDBR" ] && sed -i '/<graph_kv key="0xA1000000" value=/s/0xA1000001/0xA100000E/g' "$FILE"
          if [ -n "$Q_MBDRC" ]; then
            if [ -n "$SOC_PLAT" ] && [ "$SOC_PLAT" -ge 8700 ]; then
              for ID in "PAL_DEVICE_OUT_WIRED_HEADSET,PAL_DEVICE_OUT_WIRED_HEADPHONE" "PAL_DEVICE_OUT_USB_DEVICE,PAL_DEVICE_OUT_USB_HEADSET" "PAL_DEVICE_OUT_BLUETOOTH_SCO" "PAL_DEVICE_OUT_BLUETOOTH_BLE" "PAL_DEVICE_OUT_BLUETOOTH_A2DP"; do
                for STREAM in "PAL_STREAM_DEEP_BUFFER,PAL_STREAM_PCM_OFFLOAD,PAL_STREAM_COMPRESSED,PAL_STREAM_LOW_LATENCY,PAL_STREAM_GENERIC" "PAL_STREAM_DEEP_BUFFER,PAL_STREAM_PCM_OFFLOAD,PAL_STREAM_COMPRESSED,PAL_STREAM_LOW_LATENCY,PAL_STREAM_GENERIC,PAL_STREAM_SPATIAL_AUDIO" "PAL_STREAM_COMPRESSED,PAL_STREAM_DEEP_BUFFER,PAL_STREAM_LOW_LATENCY,PAL_STREAM_PCM_OFFLOAD,PAL_STREAM_SPATIAL_AUDIO" "PAL_STREAM_COMPRESSED,PAL_STREAM_DEEP_BUFFER,PAL_STREAM_LOW_LATENCY,PAL_STREAM_PCM_OFFLOAD"; do
                  for VAL in "0xAC000002" "0xAC000009" "0xac000100"; do
                    awk -v id="$ID" -v stream="$STREAM" -v val="$VAL" 'BEGIN{inside_devicepp=0;inside_keys=0}/<devicepp id="[^"]*"/ {if($0~("<devicepp id=\"" id "\"")) inside_devicepp=1} /<\/devicepp>/ {inside_devicepp=0; inside_keys=0} /<keys_and_values StreamType="[^"]*"/ {if(inside_devicepp && $0~("<keys_and_values StreamType=\"" stream "\"")) inside_keys=1} /<\/keys_and_values>/ {inside_keys=0} (inside_devicepp && inside_keys && $0~("<graph_kv key=\"0xAC000000\" value=\"" val "\"")) {next} {print}' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                  done
                done
              done
              for ID in "PAL_DEVICE_OUT_SPEAKER" "PAL_DEVICE_OUT_HANDSET"; do
                for STREAM in "PAL_STREAM_DEEP_BUFFER,PAL_STREAM_PCM_OFFLOAD,PAL_STREAM_COMPRESSED,PAL_STREAM_GENERIC,PAL_STREAM_LOW_LATENCY,PAL_STREAM_SPATIAL_AUDIO" "PAL_STREAM_DEEP_BUFFER,PAL_STREAM_PCM_OFFLOAD,PAL_STREAM_COMPRESSED,PAL_STREAM_LOW_LATENCY,PAL_STREAM_GENERIC" "PAL_STREAM_DEEP_BUFFER,PAL_STREAM_PCM_OFFLOAD,PAL_STREAM_COMPRESSED,PAL_STREAM_LOW_LATENCY,PAL_STREAM_GENERIC,PAL_STREAM_SPATIAL_AUDIO" "PAL_STREAM_LOW_LATENCY"; do
                  for VAL in "0xAC000002" "0xAC000009"; do
                    awk -v id="$ID" -v stream="$STREAM" -v val="$VAL" 'BEGIN{inside_devicepp=0;inside_keys=0}/<devicepp id="[^"]*"/ {if($0~("<devicepp id=\"" id "\"")) inside_devicepp=1} /<\/devicepp>/ {inside_devicepp=0; inside_keys=0} /<keys_and_values StreamType="[^"]*"/ {if(inside_devicepp && $0~("<keys_and_values StreamType=\"" stream "\"")) inside_keys=1} /<\/keys_and_values>/ {inside_keys=0} (inside_devicepp && inside_keys && $0~("<graph_kv key=\"0xAC000000\" value=\"" val "\"")) {next} {print}' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                  done
                done
              done
            fi
          fi
        done
        purge
      fi
    fi
    if [ -n "$AMCP" ] && [ -z "$D_APOLICY" ]; then
      if [ -n "$Q_CBIT_PROCEED" ] || [ -n "$U_APDBR" ] || [ -n "$Q_DSPOD" ]; then
        for OFILE in ${AMCP}; do
          ( nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"
            if [ -n "$Q_CBIT_PROCEED" ]; then
              case "$Q_CBIT" in "S16_LE") AMCP_BIT=INT_16_BIT ;; "S24_LE") AMCP_BIT=FIXED_Q_8_24 ;; "S24_3LE") AMCP_BIT=INT_24_BIT ;; "S32_LE") AMCP_BIT=INT_32_BIT ;; esac
              for name in "low_latency_out" "raw_out" "mmap_no_irq_out"; do
                awk -v mname="$name" -v bit="$AMCP_BIT" '/<mixPort/ && index($0, "name=\"" mname "\"") { inside_mixPort = 1 } inside_mixPort { sub(/pcmType="[^"]*"/, "pcmType=\"" bit "\"") } /<\/mixPort>/ { inside_mixPort = 0 } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
              done
              for name in "wired_headset" "wired_headphones" "line_out" "hdmi_out" "usb_device_out" "usb_headset"; do
                awk -v name="$name" -v bit="$AMCP_BIT" '/<devicePort/ && index($0, "tagName=\"" name "\"") { inside_devicePort = 1 } inside_devicePort { sub(/pcmType="[^"]*"/, "pcmType=\"" bit "\"") } /<\/devicePort>/ { inside_devicePort = 0 } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
              done
            fi
            [ -n "$U_APDBR" ] && sed -i '/<routes>/,/<\/routes>/{/sink="earpiece"/b;/sink="speaker"/b;s/deep_buffer_out,//g;s/,$//}' "$FILE"; [ -n "$Q_DSPOD" ] && sed -i '/<routes>/,/<\/routes>/{/sink="earpiece"/b;/sink="speaker"/b;s/compress_offload_out,//g;s/,$//}' "$FILE" )
        done
        purge
      fi
    fi
    if [ -n "$BEC" ]; then
      if [ -n "$Q_CBIT_PROCEED" ] || [ -n "$Q_CSMPL_PROCEED" ] || [ -n "$Q_BTCSMPL_PROCEED" ]; then
        ui_print " "; ui_print " - Patching ARE AGM device interface"
        for OFILE in ${BEC}; do
          ( nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"
            case "$Q_CBIT" in "S32_LE") BEC_QB=32 BEC_FMT=PCM_FORMAT_S32_LE ;; "S24_3LE") BEC_QB=24 BEC_FMT=PCM_FORMAT_S24_3LE ;; "S24_LE") BEC_QB=24 BEC_FMT=PCM_FORMAT_S24_LE ;; "S16_LE") BEC_QB=16 BEC_FMT=PCM_FORMAT_S16_LE ;; esac; case "$Q_CSMPL" in "KHZ_44P1") BEC_QS=44100 ;; "KHZ_48") BEC_QS=48000 ;; "KHZ_88P2") BEC_QS=88200 ;; "KHZ_96") BEC_QS=96000 ;; "KHZ_176P4") BEC_QS=176400 ;; "KHZ_192") BEC_QS=192000 ;; "KHZ_352P8") BEC_QS=352800 ;; "KHZ_384") BEC_QS=384000 ;; esac; case "$Q_BTCSMPL" in "KHZ_44P1") BEC_QBS=44100 ;; "KHZ_48") BEC_QBS=48000 ;; "KHZ_96") BEC_QBS=96000 ;; esac
            if grep -q 'USB_AUDIO-RX' "$FILE"; then
              if [ -n "$Q_CBIT_PROCEED" ] && [ -n "$Q_CSMPL_PROCEED" ]; then
                awk -v QS="$BEC_QS" -v QB="$BEC_QB" -v FMT="$BEC_FMT" '$0 ~ /<device name="USB_AUDIO-RX"/ && $0 ~ /\/>/ { sub(/rate="[^"]*"/, "rate=\"" QS "\""); sub(/bits="[^"]*"/, "bits=\"" QB "\""); if ($0 ~ /format="[^"]*"/) { sub(/format="[^"]*"/, "format=\"" FMT "\"") } else { sub(/\/>$/, " format=\"" FMT "\" />") } } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
              else
                if [ -n "$Q_CBIT_PROCEED" ] && [ -n "$Q_HDSPBW" ]; then
                  awk -v QB="$BEC_QB" -v FMT="$BEC_FMT" '$0 ~ /<device name="USB_AUDIO-RX"/ && $0 ~ /\/>/ { sub(/bits="[^"]*"/, "bits=\"" QB "\""); if ($0 ~ /format="[^"]*"/) { sub(/format="[^"]*"/, "format=\"" FMT "\"") } else { sub(/\/>$/, " format=\"" FMT "\" />") } } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                else
                  [ -n "$Q_HDSPBW" ] && awk -v QB="$BEC_QB" '$0 ~ /<device name="USB_AUDIO-RX"/ && $0 ~ /\/>/ { sub(/bits="[^"]*"/, "bits=\"" QB "\"") } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"; [ -n "$Q_CBIT_PROCEED" ] && awk -v QB="$BEC_QB" -v FMT="$BEC_FMT" '$0 ~ /<device name="USB_AUDIO-RX"/ && $0 ~ /\/>/ { sub(/bits="[^"]*"/, "bits=\"" QB "\""); if ($0 ~ /format="[^"]*"/) { sub(/format="[^"]*"/, "format=\"" FMT "\"") } else { sub(/\/>$/, " format=\"" FMT "\" />") } } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                fi
                [ -n "$Q_CSMPL_PROCEED" ] && awk -v QS="$BEC_QS" '$0 ~ /<device name="USB_AUDIO-RX"/ && $0 ~ /\/>/ { sub(/rate="[^"]*"/, "rate=\"" QS "\"") } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
              fi
            else
              [ -n "$RMA" ] && [ -n "$Q_CBIT_PROCEED" ] && [ -n "$Q_CSMPL_PROCEED" ] && sed -i "/<config>/a \    <device name=\"USB_AUDIO-RX\" rate=\"$BEC_QS\" ch=\"2\" bits=\"$BEC_QB\" format=\"$BEC_FMT\"\/>" "$FILE"
            fi
            if [ -n "$RMA" ] && [ "$SOC_SKU" != "bengal" ] && [ "$SOC_SKU" != "monaco" ]; then
              if grep -q 'CODEC_DMA-LPAIF_RXTX-RX-0' "$FILE"; then
                if [ -n "$Q_CBIT_PROCEED" ] && [ -n "$Q_CSMPL_PROCEED" ]; then
                  awk -v QS="$BEC_QS" -v QB="$BEC_QB" -v FMT="$BEC_FMT" '$0 ~ /<device name="CODEC_DMA-LPAIF_RXTX-RX-0"/ && $0 ~ /\/>/ { sub(/rate="[^"]*"/, "rate=\"" QS "\""); sub(/bits="[^"]*"/, "bits=\"" QB "\""); if ($0 ~ /format="[^"]*"/) { sub(/format="[^"]*"/, "format=\"" FMT "\"") } else { sub(/\/>$/, " format=\"" FMT "\" />") } } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                else
                  if [ -n "$Q_CBIT_PROCEED" ] && [ -n "$Q_HDSPBW" ]; then
                    awk -v QB="$BEC_QB" -v FMT="$BEC_FMT" '$0 ~ /<device name="CODEC_DMA-LPAIF_RXTX-RX-0"/ && $0 ~ /\/>/ { sub(/bits="[^"]*"/, "bits=\"" QB "\""); if ($0 ~ /format="[^"]*"/) { sub(/format="[^"]*"/, "format=\"" FMT "\"") } else { sub(/\/>$/, " format=\"" FMT "\" />") } } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                  else
                    [ -n "$Q_HDSPBW" ] && awk -v QB="$BEC_QB" '$0 ~ /<device name="CODEC_DMA-LPAIF_RXTX-RX-0"/ && $0 ~ /\/>/ { sub(/bits="[^"]*"/, "bits=\"" QB "\"") } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"; [ -n "$Q_CBIT_PROCEED" ] && awk -v QB="$BEC_QB" -v FMT="$BEC_FMT" '$0 ~ /<device name="CODEC_DMA-LPAIF_RXTX-RX-0"/ && $0 ~ /\/>/ { sub(/bits="[^"]*"/, "bits=\"" QB "\""); if ($0 ~ /format="[^"]*"/) { sub(/format="[^"]*"/, "format=\"" FMT "\"") } else { sub(/\/>$/, " format=\"" FMT "\" />") } } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                  fi
                  [ -n "$Q_CSMPL_PROCEED" ] && awk -v QS="$BEC_QS" '$0 ~ /<device name="CODEC_DMA-LPAIF_RXTX-RX-0"/ && $0 ~ /\/>/ { sub(/rate="[^"]*"/, "rate=\"" QS "\"") } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                fi
              else
                [ -n "$Q_CBIT_PROCEED" ] && [ -n "$Q_CSMPL_PROCEED" ] && sed -i "/<config>/a \    <device name=\"CODEC_DMA-LPAIF_RXTX-RX-0\" rate=\"$BEC_QS\" ch=\"2\" bits=\"$BEC_QB\" format=\"$BEC_FMT\"\/>" "$FILE"
              fi
            fi
            if [ -n "$RMA" ]; then
              if grep -q 'SLIM-DEV1-RX-6' "$FILE"; then
                if [ -n "$Q_CBIT_PROCEED" ] && [ -n "$Q_CSMPL_PROCEED" ]; then
                  awk -v QS="$BEC_QS" -v QB="$BEC_QB" -v FMT="$BEC_FMT" '$0 ~ /<device name="SLIM-DEV1-RX-6"/ && $0 ~ /\/>/ { sub(/rate="[^"]*"/, "rate=\"" QS "\""); sub(/bits="[^"]*"/, "bits=\"" QB "\""); if ($0 ~ /format="[^"]*"/) { sub(/format="[^"]*"/, "format=\"" FMT "\"") } else { sub(/\/>$/, " format=\"" FMT "\" />") } } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                else
                  if [ -n "$Q_CBIT_PROCEED" ] && [ -n "$Q_HDSPBW" ]; then
                    awk -v QB="$BEC_QB" -v FMT="$BEC_FMT" '$0 ~ /<device name="SLIM-DEV1-RX-6"/ && $0 ~ /\/>/ { sub(/bits="[^"]*"/, "bits=\"" QB "\""); if ($0 ~ /format="[^"]*"/) { sub(/format="[^"]*"/, "format=\"" FMT "\"") } else { sub(/\/>$/, " format=\"" FMT "\" />") } } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                  else
                    [ -n "$Q_HDSPBW" ] && awk -v QB="$BEC_QB" '$0 ~ /<device name="SLIM-DEV1-RX-6"/ && $0 ~ /\/>/ { sub(/bits="[^"]*"/, "bits=\"" QB "\"") } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"; [ -n "$Q_CBIT_PROCEED" ] && awk -v QB="$BEC_QB" -v FMT="$BEC_FMT" '$0 ~ /<device name="SLIM-DEV1-RX-6"/ && $0 ~ /\/>/ { sub(/bits="[^"]*"/, "bits=\"" QB "\""); if ($0 ~ /format="[^"]*"/) { sub(/format="[^"]*"/, "format=\"" FMT "\"") } else { sub(/\/>$/, " format=\"" FMT "\" />") } } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                  fi
                  [ -n "$Q_CSMPL_PROCEED" ] && awk -v QS="$BEC_QS" '$0 ~ /<device name="SLIM-DEV1-RX-6"/ && $0 ~ /\/>/ { sub(/rate="[^"]*"/, "rate=\"" QS "\"") } { print }' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
                fi
              else
                [ -n "$Q_CBIT_PROCEED" ] && [ -n "$Q_CSMPL_PROCEED" ] && sed -i "/<config>/a \    <device name=\"SLIM-DEV1-RX-6\" rate=\"$BEC_QS\" ch=\"2\" bits=\"$BEC_QB\" format=\"$BEC_FMT\"\/>" "$FILE"
              fi
              if [ -n "$Q_BTCSMPL_PROCEED" ]; then
                if grep -q 'SLIM-DEV1-RX-7' "$(echo "$RMA" | head -n 1)"; then
                  sed -i "/<\/config>/i\  <device name=\"SLIM-DEV1-RX-7\" rate=\"$BEC_QBS\" ch=\"1\" />" "$FILE"
                elif grep -q 'SLIM-DEV2-RX-7' "$(echo "$RMA" | head -n 1)"; then
                  sed -i "/<\/config>/i\  <device name=\"SLIM-DEV2-RX-7\" rate=\"$BEC_QBS\" ch=\"1\" />" "$FILE"
                fi
              fi
            fi )
        done
        purge
      fi
    fi
    if [ -n "$KVH" ]; then
      ui_print " "; ui_print " - Patching ARE AGM KV interface"
      for OFILE in ${KVH}; do
        nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"
        for name in "DataLogging" "Equalizer" "Asphere" "Virtualizer_Switch" "Reverb_Switch" "PBE_Switch" "BASS_BOOST_Switch" "MISOUND_HPH_EQ_ENABLE" "MISOUND_HPH_MUSICMODE_ENABLE" "MISOUND_HPH_MODULE_SWITCH" "MISOUND_HPH_SWITCH" "MISOUND_HPH_EARCOMP_ENABLE"; do
          sed -i "#<KEY name=\"$name\"#,#</KEY># s#<VALUE val=\"0x1\" name=\"On\"/>#<VALUE val=\"0x0\" name=\"On\"/>#" "$FILE"
        done
      done
      purge
    fi
    [ -n "$QHPFM" ] && printf 'find /sys/module -name "*high_perf_mode" -exec sh -c '\''echo 1 > "$0"'\'' {} \;\n' >> "$POSTFS"; [ -n "$QSMAS" ] && printf 'find /sys/module -name "*maximum_substreams" -exec sh -c '\''echo 16 > "$0"'\'' {} \;\n' >> "$POSTFS"; [ -n "$Q_CPGD" ] && [ -n "$QDCCE" ] && { printf 'find /sys/module -name "*collapse_enable" -exec sh -c '\''echo 0 > "$0"'\'' {} \;\n' >> "$POSTFS"; printf 'find /sys/module -name "*collapse_timer" -exec sh -c '\''echo 1 > "$0"'\'' {} \;\n' >> "$POSTFS"; }; [ "$OEM" = "LG" ] && [ -n "$Q_LGHIM" ] && [ -n "$QMFAM" ] && printf 'find /sys/module -name "*force_advanced_mode" -exec sh -c '\''echo 1 > "$0"'\'' {} \;\n' >> "$POSTFS"
  fi
  if [ -n "$TENZ" ]; then
    if [ -n "$TCC" ] && [ -n "$U_APDBR" ]; then
      ui_print " "; ui_print " - Patching AOC tuning config"
      for OFILE in ${TCC}; do
        nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"
        for name in "usecase_playback_usb_blackbird_headset" "usecase_playback_usb_others_headset" "usecase_playback_usb_dongle_4_pin_headset" "usecase_playback_usb_dongle_3_pin_headphone" "usecase_playback_a2dp"; do
          sed -i "#<usecase-node id=\"$name\" type=\"playback\"#,#</usecase-node># { /<mode-ref node=\"sound_deep_buffer\" \/>/d; }" "$FILE"
        done
      done
      purge
    fi
    find /vendor/etc/sensors/registry -maxdepth 1 -type f \( -name "komodo_*.reg" -o -name "caiman_*.reg" -o -name "tokay_*.reg" \) 2>/dev/null && mv -f "$VALI"/_ "$MODPATH"/vendor/bin/hw/android.hardware.audio.service-aidl.aoc
    if [ -n "$TPC" ] && [ -z "$D_HAL" ]; then
      for OFILE in ${TPC}; do
        nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"; case $T_CSMPL in "SR_176P4K") MIX_RS=176400 ;; "SR_192K") MIX_RS=192000 ;; *) MIX_RS=96000 ;; esac; sed -i "s/MaxSamplingRate=.*/MaxSamplingRate=$MIX_RS/" "$FILE"
      done
      purge
    fi
  fi
  if [ -n "$MTK" ]; then
    if [ -n "$MPLAT" ] && [ -z "$D_HAL" ]; then
      ui_print " "; ui_print " - Patching HAL config"
      for OFILE in ${MPLAT}; do
        nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"; sed -i 's/<Option>0x99, 1<\/Option>/<Option>0x99, 0<\/Option>/g' "$FILE"
        for name in 0x90 0xae; do
          sed -i "#<SetAudioCommand>#,#</SetAudioCommand>#s#</SetAudioCommand>#        <Option>\"$name\", 1</Option>\n</SetAudioCommand>#" "$FILE"
        done
        sed -i '/<SetParameters>/,/<\/SetParameters>/s#</SetParameters>#        <Option>SetHiFiDACStatus=1</Option>\n</SetParameters>#' "$FILE"; sed -i '#<GetParameters>#,#</GetParameters>#s#</GetParameters>#        <Option>GetHiFiDACStatus</Option>\n</GetParameters>#' "$FILE"
      done
      purge
    fi
    if [ -n "$M_DRC" ]; then
      for OFILE in ${MPDRC}; do
        nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"
        for name in DRC_Th DRC_Gn; do
          for id in 1 2 4 9; do
            sed -i "#<ParamUnit param_id=\"$id\">#,#</ParamUnit># s#<Param name=\"$name\" value=\"[^\"]*\"#<Param name=\"$name\" value=\"0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0\"#" "$FILE"
          done
        done
      done
      purge
    fi
    if [ -n "$U_BTDAO" ]; then
      for OFILE in ${MAUP}; do
        nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"; sed -i 's/<Param name="MTK_A2DP_OFFLOAD_SUPPORT" value=".*" \/>/<Param name="MTK_A2DP_OFFLOAD_SUPPORT" value="no" \/>/' "$FILE"
      done
      purge
    fi
  fi
  if [ -n "$EXY" ] && [ -n "$SAPA" ]; then
    ui_print " "; ui_print " - Patching config"
    for OFILE in ${SAPA}; do
      nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"; patch_xml -s "$FILE" '/feed/feature[@name="support_powersaving_mode"]' "false"; patch_xml -s "$FILE" '/feed/feature[@name="support_samplerate_48000"]' "true"; patch_xml -s "$FILE" '/feed/feature[@name="support_samplerate_44100"]' "false"; patch_xml -s "$FILE" '/feed/feature[@name="support_samplerate_96000"]' "true"; patch_xml -s "$FILE" '/feed/feature[@name="support_samplerate_192000"]' "true"; patch_xml -s "$FILE" '/feed/feature[@name="support_samplerate_352000"]' "true"; patch_xml -s "$FILE" '/feed/feature[@name="support_samplerate_384000"]' "true"; patch_xml -s "$FILE" '/feed/feature[@name="support_low_latency"]' "true"; patch_xml -s "$FILE" '/feed/feature[@name="support_mid_latency"]' "false"; patch_xml -s "$FILE" '/feed/feature[@name="support_high_latency"]' "false"; patch_xml -s "$FILE" '/feed/feature[@name="support_playback_device"]' "true"; patch_xml -s "$FILE" '/feed/feature[@name="support_boost_mode"]' "true"
    done
    purge
  fi
  if [ -n "$OMD" ]; then
    for OFILE in ${OMD}; do
      ( nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"; sed -i '/<name>com.spotify.music<\/name>/,/<attribute>1<\/attribute>/d' "$FILE"; sed -i '/<name>com.soundcloud.android<\/name>/,/<attribute>1<\/attribute>/d' "$FILE"; sed -i '/<name>com.google.android.music<\/name>/,/<attribute>1<\/attribute>/d' "$FILE"; blocknames="dolby-surround-sound game-bt-delay"
        for BLOCK in $blocknames; do
          for PNAME in "com.qobuz.music" "com.google.android.apps.youtube.music" "com.aspiro.tidal" "com.extreamsd.usbaudioplayerpro" "com.neutroncode.mp" "com.hiby.music" "com.google.android.music" "com.soundcloud.android" "com.spotify.music" "com.maxmpz.audioplayer" "com.google.android.youtube" "com.fiio.music" "com.apple.android.music"; do
            awk -v block="$BLOCK" -v pname="$PNAME" '{print; if ($0 ~ "<" block ">") {print "    <name>" pname "</name>"; print "    <attribute>null</attribute>"; print ""}}' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
          done
        done
        unset blocknames
        [ -n "$U_APDBR" ] && blocknames="audio-choppy-boost donot-force-deepbuffer forbid-effect-volume" || blocknames="audio-choppy-boost forbid-effect-volume"
        for BLOCK in $blocknames; do
          for PNAME in "com.qobuz.music" "com.google.android.apps.youtube.music" "com.aspiro.tidal" "com.extreamsd.usbaudioplayerpro" "com.neutroncode.mp" "com.hiby.music" "com.google.android.music" "com.soundcloud.android" "com.spotify.music" "com.maxmpz.audioplayer" "com.google.android.youtube" "com.fiio.music" "com.apple.android.music"; do
            awk -v block="$BLOCK" -v pname="$PNAME" '{print; if ($0 ~ "<" block ">") {print "    <name>" pname "</name>"; print "    <attribute>1</attribute>"; print ""}}' "$FILE" > "${FILE}.tmp" && mv "${FILE}.tmp" "$FILE"
          done
        done
        unset blocknames )
    done
    purge
  fi
  if [ -n "$OAF" ]; then
    for OFILE in ${OAF}; do
      nest "$OFILE"; cp_ch "$ORIGDIR""$OFILE" "$FILE"; format_file "$FILE"
      if [ -n "$QCP" ]; then
        case "$Q_FBUF" in "frames") sed -i '/<feature name="OPLUS_USB_PERIOD_US"/ s/config="16000"/config="30720"/' "$FILE" ;; "latency") sed -i '/<feature name="OPLUS_USB_PERIOD_US"/ s/config="16000"/config="8000"/' "$FILE" ;; *) sed -i '/<feature name="OPLUS_USB_PERIOD_US"/ s/config="16000"/config="20375"/' "$FILE" ;; esac
      else
        sed -i '/<feature name="OPLUS_USB_PERIOD_US"/ s/config="16000"/config="20375"/' "$FILE"
      fi
    done
    purge
  fi
  [ "$ROOT_MODE" = "MAG_K" ] && { mkdir -p "$MODPATH"/root && for PART in $PARTITIONS; do mv -f "$MODPATH"/system"$PART" "$MODPATH"/root; done; }; [ -n "$SDAT" ] && { sed -i -e '$a NOP="$(find /data/app -maxdepth 5 -type f \( -name "libumeng-spy.so" -o -name "libweibosdkcore.so" -o -name "libwind.so" \))"\nfor FILE in $NOP; do\n  [ ! -f "$FILE.nop" ] && mv -f "$FILE" "$FILE".nop\ndone\n' "$SERV"; }
fi
if [ -z "$D_MIXERS" ]; then
  if [ "$AML" = "true" ]; then
    . "$MODPATH"/files/telperion.sh
  else
    . "$MODPATH"/common/telperion.sh
  fi
fi
if [ "$AML" = "false" ]; then
  sed -i "s/<MODID>/$MODID/" "$MODPATH"/.aml.sh
  for i in "earendil.sh"; do
    sed -i "/\. \"\$MODPATH\"\/common\/${i}/s/^/# /" "$MODPATH/common/nauglamir.sh"; rm -f "$MODPATH"/common/$i
  done
  for i in "nauglamir.sh" "helluin.sh" "laurelin.sh" "telperion.sh"; do
    cp -f "$MODPATH"/common/$i "$MODPATH"/files/$i
  done
  rm -f "$VALI"/vc.xml; rm -f "$VALI"/svc.xml; rm -f "$VALI"/db.xml; rm -f "$VALI"/_; rm -f "$VALI"/tools.tar.xz; rm -f "$VALI"/libnorgothrond.so
fi
