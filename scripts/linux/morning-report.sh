#!/usr/bin/env bash
# =====================================================================
#  Morning Report - "How healthy is the shop server?"
#  Collects server metrics, grades each one A/B/C/F and writes an
#  HTML report card.
#
#  Usage:      bash morning-report.sh [output_dir]     (default: report)
#  Exit codes: 0 = no F grades
#              2 = at least one F  -> Jenkins marks the build UNSTABLE
# =====================================================================
set -uo pipefail

OUT_DIR="${1:-report}"
mkdir -p "$OUT_DIR"

# ---------- helpers ----------------------------------------------------
# grade VALUE A_BELOW B_BELOW C_BELOW   (lower value = better)
grade() {
  awk -v v="$1" -v a="$2" -v b="$3" -v c="$4" 'BEGIN {
    if (v < a) print "A"; else if (v < b) print "B"; else if (v < c) print "C"; else print "F" }'
}

# make command output safe to put inside HTML
esc() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }

# ---------- 1. collect + grade -----------------------------------------
HOST=$(hostname)
NOW=$(date '+%Y-%m-%d %H:%M:%S %Z')

# Uptime (higher = better): a fresh reboot may mean a crash
UP_SEC=$(cut -d. -f1 /proc/uptime)
UP_HUMAN=$(uptime -p)
if   (( UP_SEC >= 86400 )); then UP_GRADE=A
elif (( UP_SEC >= 3600 ));  then UP_GRADE=B
elif (( UP_SEC >= 600 ));   then UP_GRADE=C
else                             UP_GRADE=F
fi

# CPU load: 1-minute load average divided by the number of cores
CORES=$(nproc)
LOAD1=$(cut -d' ' -f1 /proc/loadavg)
CPU_PCT=$(awk -v l="$LOAD1" -v c="$CORES" 'BEGIN { printf "%.0f", l / c * 100 }')
CPU_GRADE=$(grade "$CPU_PCT" 50 75 100)

# Memory: "available" is what apps can still get (cache can be freed)
MEM_RAW=$(free -m)
read -r MEM_TOTAL MEM_AVAIL < <(free -m | awk '/^Mem:/ {print $2, $7}')
MEM_PCT=$(awk -v t="$MEM_TOTAL" -v a="$MEM_AVAIL" 'BEGIN { printf "%.0f", (t - a) / t * 100 }')
MEM_GRADE=$(grade "$MEM_PCT" 60 75 90)

# Disk: usage of the root filesystem
DISK_RAW=$(df -h)
DISK_PCT=$(df --output=pcent / | tail -1 | tr -dc '0-9')
DISK_GRADE=$(grade "$DISK_PCT" 60 75 85)

# Top 5 processes by CPU; grade by the busiest one
TOP_RAW=$(ps -eo pid,user,comm,%cpu,%mem --sort=-%cpu | head -n 6)
TOP_CPU=$(ps -eo %cpu --sort=-%cpu --no-headers | head -n 1 | tr -d ' ')
TOP_GRADE=$(grade "$TOP_CPU" 50 80 95)

# Docker: daemon reachable? anything restarting, unhealthy or exited?
if DOCKER_RAW=$(docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' 2>&1); then
  RUNNING=$(docker ps -q | wc -l)
  EXITED=$(docker ps -aq --filter status=exited | wc -l)
  RESTARTING=$(docker ps -aq --filter status=restarting | wc -l)
  UNHEALTHY=$(docker ps -aq --filter health=unhealthy | wc -l)
  DOCKER_VALUE="$RUNNING running, $EXITED exited, $RESTARTING restarting, $UNHEALTHY unhealthy"
  if   (( RESTARTING + UNHEALTHY > 0 )); then DOCKER_GRADE=F
  elif (( EXITED > 0 ));                 then DOCKER_GRADE=C
  else                                        DOCKER_GRADE=A
  fi
else
  DOCKER_VALUE="Docker daemon not reachable"
  DOCKER_GRADE=F
fi

# Open ports: count TCP ports listening on non-loopback addresses (attack surface)
PORTS_RAW=$(ss -tulpn 2>/dev/null)
PUBLIC_PORTS=$(ss -tlnH 2>/dev/null | awk '{print $4}' \
  | grep -vE '^(127\.|\[::1\]|\[::ffff:127\.)' | awk -F: '{print $NF}' | sort -un | wc -l)
PORTS_GRADE=$(grade "$PUBLIC_PORTS" 6 11 16)

# Overall grade = the worst one (A < B < C < F, also alphabetically)
OVERALL=A
for g in $UP_GRADE $CPU_GRADE $MEM_GRADE $DISK_GRADE $TOP_GRADE $DOCKER_GRADE $PORTS_GRADE; do
  [[ $g > $OVERALL ]] && OVERALL=$g
done

# ---------- 2. console summary (shows in the Jenkins log) --------------
printf '%-16s %-45s %s\n' "METRIC" "VALUE" "GRADE"
printf '%-16s %-45s %s\n' "Uptime"         "$UP_HUMAN"                              "$UP_GRADE"
printf '%-16s %-45s %s\n' "CPU load"       "load $LOAD1 on $CORES cores = ${CPU_PCT}%" "$CPU_GRADE"
printf '%-16s %-45s %s\n' "Memory"         "${MEM_PCT}% used (${MEM_TOTAL} MB total)" "$MEM_GRADE"
printf '%-16s %-45s %s\n' "Disk /"         "${DISK_PCT}% used"                      "$DISK_GRADE"
printf '%-16s %-45s %s\n' "Top process"    "${TOP_CPU}% CPU"                         "$TOP_GRADE"
printf '%-16s %-45s %s\n' "Docker"         "$DOCKER_VALUE"                           "$DOCKER_GRADE"
printf '%-16s %-45s %s\n' "Open ports"     "$PUBLIC_PORTS public TCP ports"          "$PORTS_GRADE"
echo "OVERALL GRADE: $OVERALL"

# ---------- 3. HTML report card ----------------------------------------
# CSS goes in its own file: Jenkins' Content Security Policy blocks
# inline <style> in published reports, but allows stylesheets from 'self'.
cat > "$OUT_DIR/style.css" <<'CSS'
body  { font-family: Segoe UI, Arial, sans-serif; background: #f6f1e7; color: #2b2118; margin: 2rem; }
h1    { margin-bottom: .2rem; }
.sub  { color: #6b5a48; margin-top: 0; }
table { border-collapse: collapse; width: 100%; max-width: 900px; background: #fff; }
th, td { border: 1px solid #e2d6c3; padding: .55rem .8rem; text-align: left; }
th    { background: #6f4e37; color: #fff; }
.g    { font-weight: bold; text-align: center; width: 4rem; font-size: 1.2rem; }
.A    { background: #c8f2c2; color: #1d6b12; }
.B    { background: #e3f1b0; color: #56670b; }
.C    { background: #ffe4a8; color: #8a5a00; }
.F    { background: #ffc4c4; color: #a10f0f; }
.overall { display: inline-block; padding: .4rem 1rem; border-radius: 6px; font-size: 1.4rem; }
pre   { background: #2b2118; color: #f6f1e7; padding: .8rem; overflow-x: auto; max-width: 900px; }
.legend td { font-size: .9rem; }
CSS

row() {  # metric value grade
  printf '<tr><td>%s</td><td>%s</td><td class="g %s">%s</td></tr>\n' "$1" "$2" "$3" "$3"
}

{
cat <<HTML
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Morning Report - $HOST</title>
<link rel="stylesheet" href="style.css">
</head>
<body>
<h1>☕ Jubayer's Tea Adda: Morning Report</h1>
<p class="sub">Server <b>$HOST</b> · generated $NOW · Fuchka Express CI</p>
<p>Overall grade: <span class="overall $OVERALL">$OVERALL</span></p>

<table>
<tr><th>Metric</th><th>Value</th><th>Grade</th></tr>
HTML
row "Hostname"      "$HOST"                                         "A"
row "Uptime"        "$UP_HUMAN"                                     "$UP_GRADE"
row "CPU load"      "load $LOAD1 on $CORES cores = ${CPU_PCT}%"     "$CPU_GRADE"
row "Memory"        "${MEM_PCT}% used of ${MEM_TOTAL} MB"           "$MEM_GRADE"
row "Disk (/)"      "${DISK_PCT}% used"                             "$DISK_GRADE"
row "Top process"   "busiest process uses ${TOP_CPU}% CPU"          "$TOP_GRADE"
row "Docker"        "$DOCKER_VALUE"                                 "$DOCKER_GRADE"
row "Open ports"    "$PUBLIC_PORTS TCP ports listening publicly"    "$PORTS_GRADE"
cat <<HTML
</table>

<h2>Grading rules</h2>
<table class="legend">
<tr><th>Metric</th><th>A</th><th>B</th><th>C</th><th>F</th></tr>
<tr><td>Uptime</td><td>&ge; 1 day</td><td>&ge; 1 hour</td><td>&ge; 10 min</td><td>&lt; 10 min (just rebooted)</td></tr>
<tr><td>CPU load / cores</td><td>&lt; 50%</td><td>&lt; 75%</td><td>&lt; 100%</td><td>&ge; 100%</td></tr>
<tr><td>Memory used</td><td>&lt; 60%</td><td>&lt; 75%</td><td>&lt; 90%</td><td>&ge; 90%</td></tr>
<tr><td>Disk used</td><td>&lt; 60%</td><td>&lt; 75%</td><td>&lt; 85%</td><td>&ge; 85%</td></tr>
<tr><td>Busiest process CPU</td><td>&lt; 50%</td><td>&lt; 80%</td><td>&lt; 95%</td><td>&ge; 95%</td></tr>
<tr><td>Docker</td><td>all OK</td><td>-</td><td>exited containers</td><td>daemon down / restarting / unhealthy</td></tr>
<tr><td>Public TCP ports</td><td>&le; 5</td><td>&le; 10</td><td>&le; 15</td><td>&gt; 15</td></tr>
</table>

<h2>Memory (free -m)</h2>
<pre>$(echo "$MEM_RAW" | esc)</pre>
<h2>Disk (df -h)</h2>
<pre>$(echo "$DISK_RAW" | esc)</pre>
<h2>Top 5 processes by CPU</h2>
<pre>$(echo "$TOP_RAW" | esc)</pre>
<h2>Docker containers (docker ps -a)</h2>
<pre>$(echo "$DOCKER_RAW" | esc)</pre>
<h2>Open ports (ss -tulpn)</h2>
<pre>$(echo "$PORTS_RAW" | esc)</pre>
</body>
</html>
HTML
} > "$OUT_DIR/index.html"

echo "Report written to $OUT_DIR/index.html"

# ---------- 4. exit code for Jenkins -----------------------------------
[[ $OVERALL == F ]] && exit 2
exit 0
