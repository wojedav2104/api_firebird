#!/usr/bin/env bash
#
# deploy.sh — Ciclo de deploy genérico para la API Backend en Dart (Firebird 2.5.9).
#
# Compila el backend Dart, lo verifica, lo intercambia con el actual de forma atómica y valida el resultado con un health check. Si el arranque falla, vuelve automáticamente al binario anterior.
#
set -euo pipefail


# ── Configuración ──────────────────────────────────────────────────────────
SERVICIO="dart_api.service"
DIR_APIS="/opt/apis"
DIR_BACKUPS="$DIR_APIS/backups"
BINARIO="api_server"
BINARIO_NUEVO="api_server.new"
MAX_BACKUPS=30
USUARIO="dart-api"
GRUPO="dart-api"
ENDPOINT_SALUD="https://www.vanguardiasystems.net/api/health"
TIEMPO_SALUD=15          # segundos totales para reintentar el health check
INTERVALO_SALUD=1        # segundos entre reintentos

# ── Ayuda ──────────────────────────────────────────────────────────────────
if [[ "${1:-}" == "--help" ]] || [[ "${1:-}" == "-h" ]]; then
  cat <<EOF
Uso: sudo $0 [opciones]

Opciones:
  --skip-analyze    No correr 'dart analyze' antes de compilar
  --no-rollback     Si el health check falla, NO volver al binario anterior
  --help, -h        Mostrar esta ayuda

Ciclo:
  0. dart pub get automático si .dart_tool falta o viene de Windows
  1. Pre-flight (root, paths, dart, curl, systemd unit)
  2. dart analyze (salteable)
  3. dart compile exe → api_server.new
  4. chown dart-api:dart-api api_server.new
  5. Backup del api_server actual (.bak.TIMESTAMP)
  6. systemctl stop
  7. mv api_server.new → api_server
  8. systemctl start
  9. Health check con reintentos (${TIEMPO_SALUD}s total)
 10. Si falla y --no-rollback no está: rollback automático + exit 2

Exit codes:
  0  deploy OK
  1  falló antes del swap (servicio intacto)
  2  falló después del swap (rollback aplicado)
  3  falló después del swap (sin rollback; intervención manual)
EOF
  exit 0
fi

# ── Flags ──────────────────────────────────────────────────────────────────
SKIP_ANALYZE=0
NO_ROLLBACK=0
for arg in "$@"; do
  case "$arg" in
    --skip-analyze) SKIP_ANALYZE=1 ;;
    --no-rollback)  NO_ROLLBACK=1  ;;
    *)
      echo "Flag desconocido: $arg (usá --help)" >&2
      exit 1
      ;;
  esac
done

# ── Colores ────────────────────────────────────────────────────────────────
if [ -t 1 ]; then
  ROJO=$'\033[0;31m'; VERDE=$'\033[0;32m'; AMARILLO=$'\033[0;33m'
  AZUL=$'\033[0;34m'; RESET=$'\033[0m'; NEGRITA=$'\033[1m'
else
  ROJO=""; VERDE=""; AMARILLO=""; AZUL=""; RESET=""; NEGRITA=""
fi

paso()  { echo; echo "${AZUL}${NEGRITA}▶ $*${RESET}"; }
ok()    { echo "${VERDE}✔ $*${RESET}"; }
aviso() { echo "${AMARILLO}⚠ $*${RESET}"; }
error() { echo "${ROJO}✘ $*${RESET}" >&2; }

# ── 1. Pre-flight ──────────────────────────────────────────────────────────
paso "Verificando entorno"
if [ "$(id -u)" -ne 0 ]; then
  error "Este script debe correrse como root (sudo)."
  exit 1
fi
for cmd in dart curl systemctl journalctl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    error "$cmd no está en el PATH."
    exit 1
  fi
done
if [ ! -f "$DIR_APIS/bin/server.dart" ]; then
  error "No existe $DIR_APIS/bin/server.dart."
  exit 1
fi
if ! systemctl list-unit-files "$SERVICIO" >/dev/null 2>&1; then
  error "No existe la unit $SERVICIO."
  exit 1
fi
ok "Entorno OK ($DIR_APIS, $SERVICIO)"

cd "$DIR_APIS"

# ── 1b. Carpeta de respaldos del migrador (Hito 3) ─────────────────────────
# El migrador de esquema deja ahí los .fbk previos a cada migración. El
# servicio corre como $USUARIO, así que la carpeta debe existir y ser
# suya (gbak escribe el .fbk con el usuario del proceso). Si en
# /etc/dart-api/env definiste BACKUP_DIR distinto, ajustá esta ruta.
DIR_BACKUP_MIGRADOR="/var/lib/firebird/vs_conta/backups"
mkdir -p "$DIR_BACKUP_MIGRADOR"
chown "$USUARIO:$GRUPO" "$DIR_BACKUP_MIGRADOR"
ok "Respaldos del migrador: $DIR_BACKUP_MIGRADOR (dueño $USUARIO)"

# ── 1c. Paquetes de Dart ───────────────────────────────────────────────────
# Al copiar la carpeta desde Windows viene .dart_tool/package_config.json con
# rutas file:///C:/Users/... que en Linux no resuelven ningún paquete (shelf,
# shelf_router, shelf_cors_headers, dart_jsonwebtoken): dart analyze explota
# con una cascada de errores de símbolos y warnings de "isn't referenced" que
# no tienen nada que ver con el código. Si falta o es de Windows, se regenera acá.
if [ ! -f .dart_tool/package_config.json ] \
   || grep -q 'file:///C:' .dart_tool/package_config.json 2>/dev/null \
   || grep -q 'file:///c%3A' .dart_tool/package_config.json 2>/dev/null; then
  paso "Paquetes de Dart (dart pub get)"
  rm -rf .dart_tool
  if ! dart pub get; then
    aviso "'dart pub get' falló. Reintentando con la caché local (--offline)"
    if ! dart pub get --offline; then
      error "No se pudieron resolver los paquetes de Dart. Revisá pubspec.yaml / pubspec.lock y la caché de pub."
      exit 1
    fi
  fi
  ok "Paquetes de Dart resueltos"
fi

# ── 2. dart analyze (opcional) ─────────────────────────────────────────────
if [ "$SKIP_ANALYZE" -eq 0 ]; then
  paso "dart analyze"
  set +e
  ANALYZE_OUT=$(dart analyze 2>&1)
  ANALYZE_RC=$?
  set -e
  echo "$ANALYZE_OUT" | tail -20
  # rc=1 (errores), rc=3 (errores + warnings) → bloquean.
  # rc=2 (solo warnings) → NO bloquea, los warnings no rompen el runtime.
  if [ "$ANALYZE_RC" -eq 1 ] || [ "$ANALYZE_RC" -eq 3 ]; then
    error "dart analyze encontró errores (rc=$ANALYZE_RC). Servicio intacto."
    exit 1
  fi
  if [ "$ANALYZE_RC" -eq 2 ]; then
    aviso "Analyze con warnings (rc=2). Deploy continúa."
  else
    ok "Analyze OK"
  fi
else
  aviso "Analyze salteado (--skip-analyze)"
fi

# ── 3. Compilar a .new ─────────────────────────────────────────────────────
paso "Compilando a $BINARIO_NUEVO"
rm -f "$BINARIO_NUEVO"
if ! dart compile exe bin/server.dart -o "$BINARIO_NUEVO"; then
  error "Compilación falló. Servicio intacto (sigue con el binario anterior)."
  exit 1
fi
if [ ! -f "$BINARIO_NUEVO" ] || [ ! -x "$BINARIO_NUEVO" ]; then
  error "$BINARIO_NUEVO no existe o no es ejecutable."
  exit 1
fi
ok "Compilado: $(stat -c%s "$BINARIO_NUEVO") bytes"

# ── 4. Permisos del binario NUEVO ──────────────────────────────────────────
paso "Asignando permisos al binario nuevo"
chown "$USUARIO:$GRUPO" "$BINARIO_NUEVO"
chmod 750 "$BINARIO_NUEVO"
ok "Propietario: $(stat -c '%U:%G %A' "$BINARIO_NUEVO")"

# ── 5. Backup del binario actual ───────────────────────────────────────────
BINARIO_BAK=""
if [ -f "$BINARIO" ]; then
  paso "Backup del binario actual"
  mkdir -p "$DIR_BACKUPS"
  BINARIO_BAK="$DIR_BACKUPS/${BINARIO}.bak.$(date +%Y%m%d_%H%M%S)"
  cp -a "$BINARIO" "$BINARIO_BAK"
  ok "Backup en $BINARIO_BAK"

  # Mantener como máximo los $MAX_BACKUPS respaldos más nuevos
  mapfile -t SOBRANTES < <(
    ls -1t "$DIR_BACKUPS/${BINARIO}.bak."* 2>/dev/null | tail -n +"$((MAX_BACKUPS + 1))" || true
  )
  if [ "${#SOBRANTES[@]}" -gt 0 ]; then
    rm -f -- "${SOBRANTES[@]}"
    aviso "Eliminados ${#SOBRANTES[@]} backup(s) antiguo(s) (se conservan los últimos $MAX_BACKUPS)."
  fi
else
  aviso "No hay binario actual (primer deploy). Sin backup."
fi

# ── 6. Swap atómico ────────────────────────────────────────────────────────
paso "Deteniendo $SERVICIO"
systemctl stop "$SERVICIO" || true
ok "Servicio detenido"

paso "Intercambiando binario"
mv -f "$BINARIO_NUEVO" "$BINARIO"
ok "Binario nuevo en su lugar"

paso "Arrancando $SERVICIO"
if ! systemctl start "$SERVICIO"; then
  error "systemctl start falló. Revisando logs…"
  journalctl -u "$SERVICIO" -n 30 --no-pager || true
  if [ -n "$BINARIO_BAK" ] && [ "$NO_ROLLBACK" -eq 0 ]; then
    aviso "Rollback al binario anterior…"
    mv -f "$BINARIO_BAK" "$BINARIO"
    systemctl start "$SERVICIO" || true
    aviso "Rollback aplicado. El servicio corre con el binario anterior."
    exit 2
  fi
  exit 3
fi
ok "Servicio arrancado"

# ── 7. Health check con reintentos ─────────────────────────────────────────
paso "Esperando health check ($ENDPOINT_SALUD, timeout ${TIEMPO_SALUD}s)"
INTENTOS=0
ULTIMO_ERROR=""
SALUD_OK=0
while [ "$INTENTOS" -lt "$TIEMPO_SALUD" ]; do
  INTENTOS=$((INTENTOS + 1))
  if ! systemctl is-active --quiet "$SERVICIO"; then
    ULTIMO_ERROR="servicio inactivo (intento $INTENTOS)"
    sleep "$INTERVALO_SALUD"
    continue
  fi
  if RESP=$(curl -sf --max-time 3 "$ENDPOINT_SALUD" 2>&1); then
    SALUD_OK=1
    break
  fi
  ULTIMO_ERROR="$RESP"
  sleep "$INTERVALO_SALUD"
done

if [ "$SALUD_OK" -ne 1 ]; then
  error "Health check falló tras $INTENTOS intento(s): $ULTIMO_ERROR"
  journalctl -u "$SERVICIO" -n 30 --no-pager || true
  if [ -n "$BINARIO_BAK" ] && [ "$NO_ROLLBACK" -eq 0 ]; then
    aviso "Rollback al binario anterior…"
    systemctl stop "$SERVICIO" || true
    mv -f "$BINARIO_BAK" "$BINARIO"
    systemctl start "$SERVICIO" || true
    if curl -sf --max-time 3 "$ENDPOINT_SALUD" >/dev/null 2>&1; then
      aviso "Rollback OK. El servicio corre con el binario anterior."
    else
      error "Rollback aplicado pero el health check sigue fallando. Intervención manual requerida."
    fi
    exit 2
  fi
  exit 3
fi
ok "Health check OK en $INTENTOS intento(s)"

# ── 8. Reporte final ───────────────────────────────────────────────────────
echo
echo "${VERDE}${NEGRITA}═══ DEPLOY OK ═══${RESET}"
systemctl status "$SERVICIO" --no-pager | head -6 || true
echo
echo "Logs recientes:"
journalctl -u "$SERVICIO" -n 5 --no-pager || true
