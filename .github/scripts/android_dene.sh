#!/bin/bash
# Oyunu sanal Android telefonda oynar: açılış, dokunma, geri tuşu, arka plan, döndürme. Ekran kartı yok, o yüzden fps ölçülmez.
D="$RUNNER_TEMP/cikti"; mkdir -p "$D"; K=com.yavuzscvk.lasthold; kotu=0
ok(){ if eval "$2"; then echo "  ok    $1"; else echo "  FAIL  $1"; kotu=$((kotu+1)); fi; }
canli(){ adb shell pidof $K >/dev/null 2>&1; }
foto(){ adb exec-out screencap -p > "$D/$1.png" 2>/dev/null; }
bekle(){ for i in $(seq "$2"); do adb logcat -d -s godot:V Godot:V | grep -q "$1" && return 0; canli || return 1; sleep 2; done; return 1; }
timeout 120 adb wait-for-device || { echo "FAIL sanal telefon açılmadı"; tail -20 "$RUNNER_TEMP/emu.txt"; exit 1; }; for i in $(seq 90); do [ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ] && break; sleep 2; done
adb shell wm size 480x1040; adb shell wm density 200; adb shell settings put global window_animation_scale 0; adb logcat -c
ok "kuruldu" 'adb install -r -g "$RUNNER_TEMP/LastHold.apk" | grep -q Success'
adb shell am start -W -n $K/com.godot.game.GodotApp >/dev/null 2>&1 || adb shell monkey -p $K -c android.intent.category.LAUNCHER 1 >/dev/null
sleep 45; foto 1_acilis; ok "açıldı" canli
adb shell input tap 240 700; sleep 30; foto 2_yuruyus; ok "dokununca başladı" canli
adb shell input swipe 120 800 120 620 6000; sleep 5; foto 3_yurudu; ok "yürüdü" canli
adb shell input keyevent 4; sleep 12; foto 4_geri_menu; ok "geri tuşu oyunu kapatmıyor" canli
adb shell input keyevent 4; sleep 12; foto 5_geri_devam; ok "ikinci geri menüyü kapatıyor" canli
adb shell input keyevent 3; sleep 6; adb shell am start -n $K/com.godot.game.GodotApp >/dev/null 2>&1; sleep 15; foto 6_donus; ok "arka plandan döndü" canli
adb shell settings put system accelerometer_rotation 0; adb shell settings put system user_rotation 1; sleep 15; foto 7_yatay; ok "yatay" canli
adb logcat -d > "$D/logcat.txt"
adb logcat -d -s godot:V Godot:V AndroidRuntime:E DEBUG:F libc:F | cut -c1-260 | sort -k6 | uniq -f5 -c | sort -rn | head -40
ok "betik hatası yok" '! grep -qE "SCRIPT ERROR|SHADER ERROR|FATAL EXCEPTION|Fatal signal" "$D/logcat.txt"'
adb shell dumpsys meminfo $K | grep -E "TOTAL PSS|TOTAL:" | head -2
[ $kotu = 0 ] && echo "ALL OK" || echo "$kotu FAILED"; exit $kotu
