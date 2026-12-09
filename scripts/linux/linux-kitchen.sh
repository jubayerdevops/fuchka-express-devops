#!/usr/bin/env bash
# =====================================================================
#  Linux Kitchen - cleans old files in /tmp, rotates the app logs and
#  prints a summary.
#
#  Optional settings (environment variables):
#    CLEAN_DIR    folder to clean                   (default: /tmp)
#    CLEAN_DAYS   delete files older than N days    (default: 7)
#    APP_LOG_DIR  folder with the app's *.log files (default: /var/log/fuchka)
#    KEEP_LOGS    rotated copies to keep per log    (default: 5)
#    SIMULATE_FAILURE=linux  -> fail on purpose (to test the pipeline)
# =====================================================================
set -euo pipefail

CLEAN_DIR="${CLEAN_DIR:-/tmp}"
CLEAN_DAYS="${CLEAN_DAYS:-7}"
APP_LOG_DIR="${APP_LOG_DIR:-/var/log/fuchka}"
KEEP_LOGS="${KEEP_LOGS:-5}"

echo "=== Linux Kitchen on $(hostname) as $(whoami) - $(date) ==="

if [[ "${SIMULATE_FAILURE:-none}" == "linux" ]]; then
  echo "SIMULATED FAILURE: the Linux kitchen caught fire on purpose!" >&2
  exit 1
fi

# ---------- 1. clean old files -----------------------------------------
# Only OUR OWN files (-user), never other users' files, never other disks (-xdev).
mapfile -t OLD_FILES < <(find "$CLEAN_DIR" -xdev -user "$(id -u)" -type f -mtime +"$CLEAN_DAYS" 2>/dev/null)
FREED_KB=0
for f in "${OLD_FILES[@]}"; do
  size_kb=$(du -k -- "$f" | cut -f1)
  rm -f -- "$f"
  FREED_KB=$(( FREED_KB + size_kb ))
done
echo "[clean]  $CLEAN_DIR: deleted ${#OLD_FILES[@]} file(s) older than $CLEAN_DAYS day(s), freed ${FREED_KB} KB"

# ---------- 2. rotate the app logs -------------------------------------
if [[ ! -d "$APP_LOG_DIR" || ! -w "$APP_LOG_DIR" ]]; then
  echo "ERROR: log folder $APP_LOG_DIR is missing or not writable by $(whoami)" >&2
  exit 1
fi

shopt -s nullglob
LOGS=("$APP_LOG_DIR"/*.log)
shopt -u nullglob

ROTATED=0
if (( ${#LOGS[@]} == 0 )); then
  echo "[rotate] $APP_LOG_DIR: no *.log files found, nothing to rotate"
else
  # logrotate is the standard Linux tool for this. We give it our own small
  # config and state file, so it works without root.
  LOGROTATE=$(command -v logrotate || echo /usr/sbin/logrotate)
  CONF=$(mktemp)
  trap 'rm -f "$CONF"' EXIT
  cat > "$CONF" <<EOF
$APP_LOG_DIR/*.log {
    rotate $KEEP_LOGS
    compress
    missingok
    notifempty
    copytruncate
}
EOF
  for log in "${LOGS[@]}"; do [[ -s "$log" ]] && ROTATED=$(( ROTATED + 1 )); done
  "$LOGROTATE" --force --state "$APP_LOG_DIR/.logrotate.state" "$CONF"
  echo "[rotate] $APP_LOG_DIR: rotated $ROTATED non-empty log(s), keeping $KEEP_LOGS old copies each"
fi

# ---------- 3. summary -------------------------------------------------
echo
echo "------------------- Linux Kitchen summary -------------------"
printf '%-22s %s\n' "Old files deleted:"  "${#OLD_FILES[@]} (${FREED_KB} KB freed)"
printf '%-22s %s\n' "Logs rotated:"       "$ROTATED"
printf '%-22s %s\n' "Disk / now used:"    "$(df --output=pcent / | tail -1 | tr -d ' ')"
echo "Log folder now:"
ls -lh "$APP_LOG_DIR" | tail -n +2 | sed 's/^/    /'
echo "-------------------------------------------------------------"
echo "Linux kitchen is clean."
