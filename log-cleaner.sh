#!/bin/sh
set -e

usage() {
  echo "Uso: $0 <LOGDIR> [DIAS_RETENCION]"
  echo "  LOGDIR: directorio de logs (obligatorio)"
  echo "  DIAS_RETENCION: dias para borrar en historico (default 60)"
  exit 1
}

[ -n "$1" ] || usage
LOGDIR="$1"
RETENTION_DAYS="${2:-60}"

HIST="$LOGDIR/historico"
TODAY="$(date +%F)"
TRACE_FILE="$LOGDIR/log-cleaner-trace.log"
COMPRESSED_COUNT=0
DELETED_COUNT=0

[ -d "$LOGDIR" ] || { echo "ERROR: LOGDIR no existe: $LOGDIR" >&2; exit 1; }

case "$RETENTION_DAYS" in
  ''|*[!0-9]*) echo "ERROR: DIAS_RETENCION debe ser numerico" >&2; exit 1 ;;
esac

mkdir -p "$HIST"

for f in \
  "$LOGDIR"/server.log.[0-9]* \
  "$LOGDIR"/log-cleaner.log.[0-9]* \
  "$LOGDIR"/state-change.log.[0-9]* \
  "$LOGDIR"/kafka-authorizer.log.[0-9]* \
  "$LOGDIR"/controller.log.[0-9]*; do

  [ -e "$f" ] || continue

  case "$f" in
    *."$TODAY"-*) continue ;;
  esac

  if [ "${f##*.}" = "gz" ]; then
    mv -n "$f" "$HIST/" 2>/dev/null || true
  else
    gzip -f "$f"
    COMPRESSED_COUNT=$((COMPRESSED_COUNT + 1))
    mv -n "$f.gz" "$HIST/" 2>/dev/null || true
  fi
done

if [ -d "$HIST" ]; then
  DELETED_COUNT="$(find "$HIST" -type f -name "*.gz" -mtime +"$RETENTION_DAYS" | wc -l | tr -d ' ')"
  find "$HIST" -type f -name "*.gz" -mtime +"$RETENTION_DAYS" -delete
fi

printf '%s fecha=%s comprimidos=%s borrados=%s\n' \
  "$(date '+%F %T')" "$TODAY" "$COMPRESSED_COUNT" "$DELETED_COUNT" >> "$TRACE_FILE"
