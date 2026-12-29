#!/usr/bin/env bash
# Установка приложения Knob (dev.knob.companion) на магнитолу GWM так, чтобы ручка Шайбы меняла громкость.
# Кладёт одно приложение в /system/priv-app, перезагружает магнитолу и проверяет права. Инструкция — INSTALL.md.
# Не трогает другие приложения и init.rc. Получает root и пишет в системный раздел: прочтите «Риск» в инструкции.
#
#   ./install.sh status|install|uninstall --device АДРЕС:ПОРТ [--replace-data] [--no-reboot] [--yes] [--dry-run]

set -u -o pipefail

PKG="dev.knob.companion"
DEST_DIR="/system/priv-app/KnobCompanion"
DEST_APK="$DEST_DIR/KnobCompanion.apk"
MARKER="$DEST_DIR/.knob-privinstall"
XML_DEST="/system/etc/permissions/privapp-permissions-knob.xml"
CAR_PERM="android.car.permission.CAR_CONTROL_AUDIO_VOLUME"
# Права приложения: громкость автомобиля и обновление самого себя без вопросов.
PERMS="$CAR_PERM android.permission.INSTALL_PACKAGES"
SELINUX_CTX="u:object_r:system_file:s0"

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ADB="${ADB:-adb}"
DEV="${KNOB_IVI:-}"
BACKUP_ROOT="${KNOB_PRIVINSTALL_BACKUP:-$HOME/.local/share/knob-privinstall}"
DEFAULT_APK="$HERE/knob-companion.apk"
XML_SRC="$HERE/privapp-permissions-knob.xml"

CMD="install"
APK=""
WITH_XML=0
REBOOT=1
ASSUME_YES=0
DRY=0
REPLACE_DATA=0
BOOT_WAIT_S="${KNOB_BOOT_WAIT_S:-300}"

SE_ORIG=""        # getenforce до наших действий
SE_CHANGED=0      # мы переводили SELinux в Permissive и ещё не вернули

log()  { printf '%s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }
warn() { printf 'ВНИМАНИЕ: %s\n' "$*" >&2; }
die()  { printf 'ОШИБКА: %s\n' "$*" >&2; exit "${2:-1}"; }

usage() {
  sed -n '2,6p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  cat <<USAGE

Режимы:
  install    (по умолчанию) положить APK в $DEST_DIR, перезагрузить, проверить права
  uninstall  убрать $DEST_DIR (и xml), вернуть сохранённое, перезагрузить, проверить
  status     только чтение: что сейчас стоит на IVI (без root и remount)

Параметры:
  --device ADDR     адрес IVI и порт, например 192.168.0.50:5555 (или переменная KNOB_IVI)
  --replace-data    удалить обычную копию $PKG из /data (вместе с её данными) перед перезагрузкой
  --no-reboot       не перезагружать (проверка прав — потом: ./install.sh status)
  --yes             не спрашивать подтверждение
  --dry-run         только показать план, к устройству не подключаться
USAGE
}

# ---------------------------------------------------------------- разбор аргументов
while [ $# -gt 0 ]; do
  case "$1" in
    install|uninstall|status) CMD="$1" ;;
    --device)       [ $# -ge 2 ] || die "--device требует адрес"; DEV="$2"; shift ;;
    --apk)          [ $# -ge 2 ] || die "--apk требует путь"; APK="$2"; shift ;;
    --no-reboot)    REBOOT=0 ;;
    --yes|-y)       ASSUME_YES=1 ;;
    --dry-run)      DRY=1 ;;
    --replace-data) REPLACE_DATA=1 ;;
    -h|--help)      usage; exit 0 ;;
    *)              usage >&2; die "неизвестный аргумент: $1" ;;
  esac
  shift
done
[ -n "$DEV" ] || { usage >&2; die "не указан адрес магнитолы: --device АДРЕС:ПОРТ"; }
[ -n "$APK" ] || APK="$DEFAULT_APK"
SAFE_DEV="$(printf '%s' "$DEV" | tr -c 'A-Za-z0-9._-' '_')"
BDIR="$BACKUP_ROOT/$SAFE_DEV"

# ---------------------------------------------------------------- adb: всегда с -s
a()  { "$ADB" -s "$DEV" "$@"; }
sh_() { a shell "$@" | tr -d '\r'; }               # вывод без CR; код возврата — последнего в конвейере (pipefail)
getp() { sh_ "getprop $1"; }

connect() {
  "$ADB" connect "$DEV" >/dev/null 2>&1 || true
}

# Ждём, пока устройство снова ответит (после adb root / reboot TCP-соединение рвётся).
wait_device() {
  local timeout="$1" t=0
  "$ADB" disconnect "$DEV" >/dev/null 2>&1 || true
  while [ "$t" -lt "$timeout" ]; do
    connect
    if [ "$(a get-state 2>/dev/null | tr -d '\r')" = "device" ] && [ -n "$(sh_ 'echo up' 2>/dev/null)" ]; then
      return 0
    fi
    sleep 3; t=$((t + 3))
  done
  return 1
}

wait_boot() {
  local timeout="$1" t=0
  while [ "$t" -lt "$timeout" ]; do
    connect
    if [ "$(a get-state 2>/dev/null | tr -d '\r')" = "device" ] && [ "$(getp sys.boot_completed 2>/dev/null)" = "1" ]; then
      return 0
    fi
    sleep 5; t=$((t + 5))
  done
  return 1
}

# ---------------------------------------------------------------- SELinux: что изменили — вернуть
restore_selinux() {
  [ "$SE_CHANGED" = 1 ] || return 0
  local want=0
  [ "$SE_ORIG" = "Enforcing" ] && want=1
  if a shell "setenforce $want" >/dev/null 2>&1; then
    SE_CHANGED=0
    log "SELinux возвращён в $SE_ORIG."
  else
    warn "не удалось вернуть SELinux в $SE_ORIG — после перезагрузки режим вернётся сам (Permissive не сохраняется)."
  fi
}
trap restore_selinux EXIT

# ---------------------------------------------------------------- проверки на ПК
check_apk() {
  step "Проверка файла приложения"
  [ -f "$APK" ] || die "нет файла $APK — распакуйте комплект целиком"
  local sum; sum="$(sha256sum "$APK" | awk '{print $1}')"
  grep -q "^$sum " "$HERE/SHA256SUMS" 2>/dev/null \
    || die "контрольная сумма $APK не совпала с SHA256SUMS: файл повреждён или подменён. Ничего не сделано."
  log "файл: $(basename "$APK"), контрольная сумма совпала"
}

# ---------------------------------------------------------------- проверки на устройстве
is_rw_system() {
  local out line
  out="$(sh_ mount)"
  line="$(printf '%s\n' "$out" | awk '$3=="/system"')"
  [ -n "$line" ] || line="$(printf '%s\n' "$out" | awk '$3=="/"')"
  printf '%s\n' "$line" | grep -Eq '[(,]rw[,)]'
}

check_device() {
  step "Устройство $DEV (только чтение)"
  connect
  [ "$(a get-state 2>/dev/null | tr -d '\r')" = "device" ] \
    || die "магнитола $DEV не отвечает. Проверьте Wi-Fi, адрес и отладку по сети."
  local sdk verified
  sdk="$(getp ro.build.version.sdk)"
  [ -z "$sdk" ] || [ "$sdk" = 28 ] || die "на магнитоле не Android 9 (SDK $sdk) — установщик рассчитан только на Android 9"
  verified="$(getp partition.system.verified)"
  [ -z "$verified" ] || die "на магнитоле включена проверка целостности системного раздела (dm-verity): запись в него опасна. Ничего не сделано."
  if true; then
    local props; props="$(sh_ getprop)"   # через переменную: grep -q в конвейере с pipefail даёт ложный отказ (SIGPIPE)
    grep -Eiq 'r8a7795|GWM_V3' <<<"$props" \
      || die "это не похоже на IVI GWM (нет r8a7795/GWM_V3 в свойствах). Ничего не сделано."
  fi
  log "сборка: $(getp ro.build.display.id), тип $(getp ro.build.type), ro.debuggable=$(getp ro.debuggable)"
  log "ro.control_privapp_permissions='$(getp ro.control_privapp_permissions)' (пусто — белый список не применяется)"
  log "SELinux: $(sh_ getenforce)"
  local libs; libs="$(sh_ "pm list libraries")"
  if grep -qx 'library:android.car' <<<"$libs"; then
    log "библиотека android.car: есть"
  elif sh_ "ls /system/framework/android.car.jar" >/dev/null 2>&1; then
    log "android.car: нет в 'pm list libraries', но /system/framework/android.car.jar есть (на GWM — в загрузочном classpath)"
  else
    warn "android.car не найден ни в 'pm list libraries', ни в /system/framework — CarAudioManager может быть недоступен"
  fi
  local p
  p="$(sh_ "pm path $PKG" || true)"
  if [ -n "$p" ]; then log "сейчас $PKG: ${p//$'\n'/ ; }"; else log "сейчас $PKG: не установлен"; fi
  if sh_ "ls -d $DEST_DIR" >/dev/null 2>&1; then log "$DEST_DIR: есть"; else log "$DEST_DIR: нет"; fi
}

# Блок «Package [dev.knob.companion]» из dumpsys package — без блока «Hidden system packages».
pkg_block() {
  sh_ "dumpsys package $PKG" | awk -v p="Package [$PKG]" 'index($0,p){f=1;print;next} f && /^ {0,2}[^ ]/{exit} f{print}'
}

verify_privileged() {
  step "Проверка прав $PKG"
  local blk ok=1
  blk="$(pkg_block)"
  if [ -z "$blk" ]; then
    warn "пакет $PKG не найден (система не приняла APK из $DEST_DIR?)"
    return 1
  fi
  printf '%s\n' "$blk" | grep -E '^ +(codePath|versionCode|pkgFlags|privateFlags)=' | sed 's/^ */  /'
  if printf '%s\n' "$blk" | grep -q "codePath=$DEST_DIR"; then
    log "[ок] codePath = $DEST_DIR"
  else
    log "[заметка] активна копия не из $DEST_DIR: система выбрала обновление из /data поверх системной;"
    log "          годится, если PRIVILEGED и granted=true ниже подтверждены"
  fi
  if printf '%s\n' "$blk" | grep -Eq '(pkgFlags|privateFlags)=.*PRIVILEGED'; then
    log "[ок] флаг PRIVILEGED"
  else
    warn "флага PRIVILEGED нет"; ok=0
  fi
  local perm
  for perm in $PERMS; do
    if printf '%s\n' "$blk" | grep -Eq "$perm: granted=true"; then
      log "[ок] $perm: granted=true"
    else
      warn "$perm не выдано (granted=true нет)"
      printf '%s\n' "$blk" | grep "$perm" | sed 's/^ */  /' >&2 || true
      ok=0
    fi
  done
  local se; se="$(sh_ getenforce)"
  if [ "$se" = "Enforcing" ]; then log "[ок] SELinux: Enforcing"; else warn "SELinux: $se (ожидался Enforcing)"; ok=0; fi
  [ "$ok" = 1 ]
}

# Права ещё не значат, что приложение работает: 0.3.11 на GWM получила их и падала через секунду после запуска сервиса.
#   verify_running СЕКУНД — сколько ждать автозапуска (0 — только посмотреть). Код 1 — приложение падает.
verify_running() {
  step "Запуск приложения"
  local wait_s="$1" t=0 svc pid pid2
  while :; do
    svc="$(sh_ "dumpsys activity services $PKG" | grep 'ServiceRecord.*KnobService' || true)"
    pid="$(sh_ "pidof $PKG" || true)"
    grep -q 'Restarting' <<<"$svc" && { app_crashed; return 1; }
    [ -n "$svc" ] && [ -n "$pid" ] && break
    if [ "$t" -ge "$wait_s" ]; then
      log "[заметка] сервис приложения не запущен. Откройте Knob на экране, затем повторите: ./install.sh status --device $DEV"
      return 0
    fi
    sleep 5; t=$((t + 5))
  done
  if [ "$wait_s" -gt 0 ]; then   # сбой бывает и после старта, когда ответит сервис автомобиля
    sleep 10
    pid2="$(sh_ "pidof $PKG" || true)"
    [ "$pid" = "$pid2" ] || { app_crashed; return 1; }
  fi
  log "[ок] приложение запущено и работает"
}

app_crashed() {
  warn "приложение установлено, но падает при запуске. Последний сбой:"
  sh_ "logcat -d -b crash" | grep -A2 "Process: $PKG," | tail -n 3 | sed 's/^/  /' >&2 || true
}

# ---------------------------------------------------------------- резервная копия (один раз: исходное состояние)
make_backup() {
  step "Резервная копия исходного состояния → $BDIR"
  if [ -f "$BDIR/state.env" ]; then
    log "уже есть (исходное состояние сохранено ранее, не перезаписываем)"
    return 0
  fi
  mkdir -p "$BDIR/orig" || die "не могу создать $BDIR"
  local dir_state="absent" xml_state="absent"
  if sh_ "ls -d $DEST_DIR" >/dev/null 2>&1; then
    if sh_ "ls $MARKER" >/dev/null 2>&1; then
      warn "$DEST_DIR уже наш (есть метка), но резервной копии на этом ПК нет — считаем исходным «пусто»"
    else
      dir_state="present"
      a pull "$DEST_DIR" "$BDIR/orig/" >/dev/null || die "не удалось сохранить существующий $DEST_DIR"
      log "сохранён существующий $DEST_DIR (не наш: метки нет)"
    fi
  fi
  if sh_ "ls $XML_DEST" >/dev/null 2>&1; then
    xml_state="present"
    a pull "$XML_DEST" "$BDIR/orig/privapp-permissions-knob.xml" >/dev/null || die "не удалось сохранить $XML_DEST"
    log "сохранён существующий $XML_DEST"
  fi
  {
    echo "ORIG_DIR=$dir_state"
    echo "ORIG_XML=$xml_state"
    echo "ORIG_SELINUX=$SE_ORIG"
    echo "CREATED=$(date +%Y-%m-%dT%H:%M:%S)"
  } > "$BDIR/state.env"
  log "исходное состояние: каталог=$dir_state, xml=$xml_state, SELinux=$SE_ORIG"
}

# ---------------------------------------------------------------- root + remount
get_root() {
  step "Root и remount /system"
  if [ "$(sh_ 'id -u')" != "0" ]; then
    log "adb root…"
    local out rc; out="$(a root 2>&1)"; rc=$?; out="${out//$'\r'/}"
    log "  $out"
    { [ "$rc" -ne 0 ] || grep -Eqi 'cannot run as root|not permitted|refused' <<<"$out"; } \
      && die "adbd отказался работать от root (ro.debuggable не 1?)"
    wait_device 90 || die "после adb root устройство не вернулось за 90 с"
  fi
  [ "$(sh_ 'id -u')" = "0" ] || die "нет root (id -u != 0) — продолжать нельзя"
  log "root: есть"
  log "adb remount…"
  local out rc; out="$(a remount 2>&1)"; rc=$?; out="${out//$'\r'/}"
  log "  $out"
  # Остановка при любой ошибке remount: код возврата, текст и фактический режим монтирования.
  { [ "$rc" -ne 0 ] || grep -Eqi 'fail|denied|dm_verity is enabled|disable-verity|now reboot' <<<"$out"; } \
    && die "remount не удался (см. вывод выше). Ничего не записано."
  is_rw_system || die "/system не стал rw после remount. Ничего не записано."
  log "/system: rw"
}

selinux_note() { SE_ORIG="$(sh_ getenforce)"; [ -n "$SE_ORIG" ] || die "не удалось прочитать getenforce"; }

selinux_permissive() {
  [ "$SE_ORIG" = "Enforcing" ] || return 0
  log "SELinux: временно Permissive; вернём в Enforcing сразу после записи"
  SE_CHANGED=1
  a shell "setenforce 0" >/dev/null 2>&1 || { SE_CHANGED=0; warn "setenforce 0 не удалось"; return 1; }
}

# ---------------------------------------------------------------- запись файлов
dev_sha() { sh_ "sha256sum $1 2>/dev/null" | awk '{print $1}'; }

write_app() {
  local want have
  want="$(sha256sum "$APK" | awk '{print $1}')"
  have="$(dev_sha "$DEST_APK")"
  if [ -n "$have" ] && [ "$have" = "$want" ]; then
    log "APK на устройстве уже тот же (sha256 совпал) — не копируем, поправим права"
  else
    sh_ "mkdir -p $DEST_DIR" >/dev/null || return 1
    a push "$APK" "$DEST_APK" >/dev/null || return 1
  fi
  sh_ "chmod 755 $DEST_DIR && chmod 644 $DEST_APK" || return 1
  sh_ "echo 'knob-privinstall pkg=$PKG sha256=$want' > $MARKER && chmod 644 $MARKER" || return 1
  sh_ "chcon $SELINUX_CTX $DEST_DIR $DEST_APK $MARKER" || return 1
  have="$(dev_sha "$DEST_APK")"
  [ "$have" = "$want" ] || { warn "sha256 на устройстве ($have) не совпал с APK ($want)"; return 1; }
}

write_xml() {
  [ "$WITH_XML" = 1 ] || return 0
  [ -f "$XML_SRC" ] || die "нет $XML_SRC"
  a push "$XML_SRC" "$XML_DEST" >/dev/null || return 1
  sh_ "chmod 644 $XML_DEST && chcon $SELINUX_CTX $XML_DEST" || return 1
  [ "$(dev_sha "$XML_DEST")" = "$(sha256sum "$XML_SRC" | awk '{print $1}')" ] || return 1
}

do_writes() {
  write_app && write_xml
}

show_result_files() {
  sh_ "ls -lZ $DEST_DIR" | sed 's/^/  /'
  [ "$WITH_XML" = 1 ] && sh_ "ls -lZ $XML_DEST" | sed 's/^/  /'
  return 0
}

# ---------------------------------------------------------------- подтверждение и перезагрузка
confirm() {
  [ "$ASSUME_YES" = 1 ] && return 0
  if [ ! -t 0 ]; then die "нужно подтверждение, а ввод не терминал (используйте --yes)"; fi
  printf '\nПродолжить? Введите yes: '
  local ans; read -r ans
  [ "$ans" = "yes" ] || die "отменено" 0
}

reboot_and_wait() {
  step "Перезагрузка IVI"
  a reboot >/dev/null 2>&1 || true
  sleep 8
  wait_boot "$BOOT_WAIT_S" || die "IVI не вернулся за $BOOT_WAIT_S с. Дождитесь загрузки и выполните: ./install.sh status --device $DEV" 4
  log "IVI загрузился"
  sleep 5
}

print_plan_install() {
  step "План: установка"
  cat <<PLAN
  устройство:      $DEV
  APK:             $APK
  кладём:          $DEST_APK (644, $SELINUX_CTX) и метку $MARKER
  privapp-xml:     $([ "$WITH_XML" = 1 ] && echo "ДА → $XML_DEST" || echo "нет (не требуется, ro.control_privapp_permissions пуст)")
  не трогаем:      /init.rc, чужие приложения, любые другие файлы в /system
  бэкап:           $BDIR (исходное состояние, один раз)
  SELinux:         при необходимости временно Permissive, возврат в исходный режим
  обычная копия:   $([ "$REPLACE_DATA" = 1 ] && echo "если есть в /data — УДАЛИТЬ вместе с данными (--replace-data)" || echo "не трогаем (--replace-data не задан)")
  перезагрузка:    $([ "$REBOOT" = 1 ] && echo "ДА — IVI перезагрузится" || echo "нет (--no-reboot)")
  после:           проверка PRIVILEGED и granted=true для: $PERMS
PLAN
}

print_plan_uninstall() {
  step "План: удаление"
  cat <<PLAN
  устройство:      $DEV
  удаляем:         $DEST_DIR (только он) и $XML_DEST, если ставили
  возвращаем:      то, что было до нас, из $BDIR (если там что-то было)
  не трогаем:      /init.rc, чужие приложения
  перезагрузка:    $([ "$REBOOT" = 1 ] && echo "ДА — IVI перезагрузится" || echo "нет (--no-reboot)")
PLAN
}

# ---------------------------------------------------------------- режимы
cmd_status() {
  check_device
  if sh_ "ls $MARKER" >/dev/null 2>&1; then log "метка: $(sh_ "cat $MARKER")"; fi
  [ -f "$BDIR/state.env" ] && { log "резервная копия: $BDIR"; sed 's/^/  /' "$BDIR/state.env"; } || log "резервной копии на этом ПК нет"
  verify_privileged || exit 3
  verify_running 0 || exit 5
  step "Последние строки журнала приложения про громкость (если сервис запущен)"
  sh_ "logcat -d -s KnobCompanion" | grep 'громкость: бэкенд' | tail -n 3 | sed 's/^/  /' || true
  return 0
}

cmd_install() {
  print_plan_install
  if [ "$DRY" = 1 ]; then log "--dry-run: к устройству не подключались"; return 0; fi
  check_apk
  check_device
  local data_p; data_p="$(sh_ "pm path $PKG" | grep -v '^package:/system' || true)"
  if [ -n "$data_p" ]; then
    warn "$PKG уже стоит как обычное приложение (${data_p//$'\n'/ ; }). После перезагрузки система сама решит, чья копия главнее
  (при той же подписи и версии не ниже — обновлённая из /data с унаследованной привилегией; при другой подписи /data-копия
  будет удалена вместе с данными: адрес шайбы, режим)."
  fi
  confirm
  selinux_note
  get_root
  make_backup
  step "Запись в /system"
  if ! do_writes; then
    log "Запись не удалась при SELinux=$SE_ORIG."
    if [ "$SE_ORIG" = "Enforcing" ] && selinux_permissive; then
      do_writes || die "запись не удалась и в Permissive. Состояние /system: ./install.sh status --device $DEV; откат: ./install.sh uninstall --device $DEV"
    else
      die "запись не удалась. Откат: ./install.sh uninstall --device $DEV"
    fi
  fi
  sh_ sync >/dev/null || true
  restore_selinux
  log "Файлы на устройстве:"; show_result_files
  if [ "$REPLACE_DATA" = 1 ] && [ -n "$data_p" ]; then
    step "Удаление обычной копии из /data (--replace-data)"
    sh_ "pm uninstall $PKG" | sed 's/^/  /' || warn "pm uninstall не удался"
  fi
  if [ "$REBOOT" != 1 ]; then log "Перезагрузка пропущена (--no-reboot). Проверка прав после неё: ./install.sh status --device $DEV"; return 0; fi
  reboot_and_wait
  if verify_privileged; then
    verify_running 90 || die "права выданы, но приложение не работает (см. выше). Нужна исправленная версия; откат: ./install.sh uninstall --device $DEV" 5
    step "ГОТОВО: $PKG установлен как привилегированный, права выданы: $PERMS"
    log "Следующий шаг (в машине): открыть Knob, повернуть ручку шайбы, проверить громкость; журнал: adb -s $DEV logcat -s KnobCompanion"
  else
    die "установка записана, но проверка прав не прошла (см. предупреждения). Откат: ./install.sh uninstall --device $DEV" 3
  fi
}

cmd_uninstall() {
  print_plan_uninstall
  if [ "$DRY" = 1 ]; then log "--dry-run: к устройству не подключались"; return 0; fi
  check_device
  [ -f "$BDIR/state.env" ] || warn "резервной копии на этом ПК нет ($BDIR): считаем, что до нас в $DEST_DIR ничего не было"
  local ORIG_DIR="absent" ORIG_XML="absent"
  # shellcheck disable=SC1091
  [ -f "$BDIR/state.env" ] && . "$BDIR/state.env"
  # Чужое не трогаем: наш каталог без метки и без бэкапа — не удаляем.
  if sh_ "ls -d $DEST_DIR" >/dev/null 2>&1 && ! sh_ "ls $MARKER" >/dev/null 2>&1 && [ "$ORIG_DIR" != "present" ]; then
    die "$DEST_DIR есть, но метки нашей установки нет и бэкапа нет — это не наше, не трогаю."
  fi
  confirm
  selinux_note
  get_root
  step "Удаление и возврат исходного состояния"
  local removal_ok=1
  _undo() {
    sh_ "rm -rf $DEST_DIR" || return 1
    if [ "$ORIG_DIR" = "present" ]; then
      a push "$BDIR/orig/KnobCompanion" /system/priv-app/ >/dev/null || return 1
      sh_ "chcon -R $SELINUX_CTX $DEST_DIR" || return 1
      log "возвращён прежний $DEST_DIR"
    fi
    if [ "$ORIG_XML" = "present" ]; then
      a push "$BDIR/orig/privapp-permissions-knob.xml" "$XML_DEST" >/dev/null || return 1
      sh_ "chmod 644 $XML_DEST && chcon $SELINUX_CTX $XML_DEST" || return 1
    elif sh_ "ls $XML_DEST" >/dev/null 2>&1; then
      sh_ "rm -f $XML_DEST" || return 1
    fi
  }
  if ! _undo; then
    if [ "$SE_ORIG" = "Enforcing" ] && selinux_permissive; then _undo || removal_ok=0; else removal_ok=0; fi
  fi
  [ "$removal_ok" = 1 ] || die "не удалось полностью удалить. Состояние: ./install.sh status"
  sh_ sync >/dev/null || true
  restore_selinux
  if sh_ "ls -d $DEST_DIR" >/dev/null 2>&1 && [ "$ORIG_DIR" != "present" ]; then die "$DEST_DIR остался"; fi
  if [ -f "$BDIR/state.env" ]; then
    mv "$BDIR" "$BDIR.restored-$(date +%Y%m%d-%H%M%S)" && log "резервная копия помечена использованной: $BDIR.restored-*"
  fi
  if [ "$REBOOT" != 1 ]; then log "Перезагрузка пропущена (--no-reboot): пока система помнит старую копию. Проверка: ./install.sh status --device $DEV"; return 0; fi
  reboot_and_wait
  step "Проверка после удаления"
  local p; p="$(sh_ "pm path $PKG" || true)"
  if printf '%s\n' "$p" | grep -q "$DEST_DIR"; then die "$PKG всё ещё из $DEST_DIR" 3; fi
  log "[ок] системной копии нет; pm path: ${p:-пакет не установлен}"
  log "SELinux: $(sh_ getenforce)"
  step "ГОТОВО: удалено"
}

case "$CMD" in
  status)    cmd_status ;;
  install)   cmd_install ;;
  uninstall) cmd_uninstall ;;
esac
