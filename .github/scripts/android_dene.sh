#!/bin/bash
# Oyunu sanal Android telefonda oynar: açılış, dokunma, geri tuşu, arka plan, döndürme. Ekran kartı yok: fps gerçek telefonu göstermez.
# Oyun durumunu "LH ..." satırlarıyla kayda yazar (yalnızca deneme sürümünde). Görüntü de sınanır: siyah ekran geçmez.
D="$RUNNER_TEMP/cikti"; mkdir -p "$D"; K=com.yavuzscvk.lasthold; kotu=0
ok(){ if eval "$2"; then echo "  ok    $1"; else echo "  FAIL  $1"; kotu=$((kotu+1)); fi; }
canli(){ adb shell pidof $K >/dev/null 2>&1; }
say(){ adb logcat -d -s godot:V | grep -c "$1"; }
bekle(){ local n0=$3; for i in $(seq "$2"); do [ "$(say "$1")" -gt "${n0:-0}" ] && return 0; canli || return 1; sleep 3; done; return 1; }      # satır, en çok kaç kez 3 sn, önceki sayı
kareler(){ bekle "LH kare" 60 "$(say 'LH kare')"; bekle "LH kare" 60 "$(say 'LH kare')"; }                                                  # iki kez daha çizsin
foto(){ kareler; adb exec-out screencap -p > "$D/$1.png" 2>/dev/null; local s; s=$(stat -c %s "$D/$1.png"); ok "görüntü $1 ($((s/1024)) KB)" "[ $s -gt 90000 ]"; }
timeout 120 adb wait-for-device || { echo "FAIL sanal telefon açılmadı"; tail -20 "$RUNNER_TEMP/emu.txt"; exit 1; }; for i in $(seq 90); do [ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ] && break; sleep 2; done
adb shell wm size 360x780; adb shell wm density 160; adb shell settings put global window_animation_scale 0; adb shell settings put secure immersive_mode_confirmations confirmed; adb shell settings put global hide_error_dialogs 1; adb logcat -G 8M; for i in $(seq 40); do n0=$(adb logcat -d | wc -l); sleep 5; n1=$(adb logcat -d | wc -l); [ $i -gt 8 ] && [ $((n1-n0)) -lt 150 ] && break; done; echo "        sistem duruldu: $((i*5)) sn"; adb logcat -c          # the new screen size first settles, otherwise Android starts the app twice
A="$K/com.godot.game.GodotAppLauncher"; basla(){ adb shell am start -n $A --esa command_line_params "--,--grade=0" 2>&1 | grep -i error; }
ok "kuruldu" 'adb install -r -g "$RUNNER_TEMP/LastHold.apk" | grep -q Success'
t=$(date +%s); basla; sleep 12; for i in 1 2; do canli && break; echo "        yeniden başlatıldı (nedeni kayıtta: Destroying GodotActivity)"; basla; sleep 12; done; ok "açıldı ve çiziyor" 'bekle "LH kare" 140'; echo "        ilk kareler $(( $(date +%s)-t )) sn"; foto 1_acilis
adb shell input tap 262 580; ok "dokununca yürüyüş" 'bekle "LH kip WALK" 60'; foto 2_yuruyus
z(){ adb logcat -d -s godot:V | grep 'LH kare' | tail -1 | sed 's/.* z \([-0-9.]*\),.*/\1/'; }
z0=$(z); adb shell input motionevent DOWN 90 600; for y in 570 540 510 480; do adb shell input motionevent MOVE 90 $y; done; for i in $(seq 20); do sleep 2; z1=$(z); awk -v a="$z0" -v b="$z1" 'BEGIN{exit !(a-b>4)}' && break; done; foto 3_yurudu          # the virtual phone draws 7 pictures a second: wait for the walk, not for the clock
ok "yürüyor ($z0 m -> $z1 m)" 'awk -v a="$z0" -v b="$z1" "BEGIN{exit !(a-b>4)}"'
ok "buza varınca tırmanış" 'bekle "LH kip CLIMB" 60'; adb shell input motionevent UP 90 480; kareler; foto 3b_tirmanis
for i in 1 2 3; do adb shell input motionevent DOWN 270 420; sleep 2; adb shell input motionevent UP 270 420; sleep 2; done; kareler; foto 3c_vurus
ok "kazma vuruyor" '[ "$(adb logcat -d -s godot:V | grep "LH kare" | tail -1 | sed "s/.*vurus //" | tr -d "\r")" -gt 0 ]'
adb shell input keyevent 4; ok "geri: menü açılıyor" 'bekle "LH geri menu=true" 40'; foto 4_menu
adb shell input keyevent 4; ok "geri: menü kapanıyor" 'bekle "LH geri menu=false durdu=false" 40'
adb shell input keyevent 3; sleep 6; adb shell am start -n $A >/dev/null 2>&1; foto 5_donus; ok "arka plandan dönüyor" canli
adb shell settings put system accelerometer_rotation 0; adb shell settings put system user_rotation 1; sleep 5; foto 6_yatay; ok "yatay" canli
adb logcat -d > "$D/logcat.txt"
grep -aE ' godot +:|AndroidRuntime|DEBUG  ' "$D/logcat.txt" | grep -avE 'LH kare' | cut -c32-250 | head -40; grep -a 'LH kare' "$D/logcat.txt" | cut -c32-100 | tail -6
ok "betik ve gölgelendirici hatası yok" '! grep -qE "SCRIPT ERROR|SHADER ERROR|FATAL EXCEPTION|Fatal signal" "$D/logcat.txt"'
adb shell dumpsys meminfo $K | grep -E "TOTAL PSS|TOTAL:" | head -2
[ $kotu = 0 ] && echo "ALL OK" || echo "$kotu FAILED"; exit $kotu
