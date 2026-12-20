mkdir -p ~/.local/bin && cat > ~/.local/bin/analyzeSubmissions << 'EOF'
#!/bin/bash
# ~/.local/bin/analyzeSubmissions

DB_PATH="/opt/thryvo-forms/forms.db"
LIMIT=10
DAYS=0
KEY=""
LIST_KEYS=false
BAR_W=28
NAME_W=26

usage() {
  echo "Usage: analyzeSubmissions [-k json_key] [-d days] [-n top] [-l]"
  echo "  -k  Group by a key inside the JSON data (e.g. page, source, referrer)"
  echo "      Default: group by the 'form' column"
  echo "  -d  Only include the last N days (default: all time)"
  echo "  -n  Show top N results (default: 10)"
  echo "  -l  List JSON keys found in submissions and exit"
  exit 1
}

while getopts "k:d:n:l" opt; do
  case $opt in
    k) KEY="$OPTARG" ;;
    d) DAYS="$OPTARG" ;;
    n) LIMIT="$OPTARG" ;;
    l) LIST_KEYS=true ;;
    *) usage ;;
  esac
done

[[ "$LIMIT" =~ ^[0-9]+$ ]] || { echo "Invalid -n value"; exit 1; }
[[ "$DAYS"  =~ ^[0-9]+$ ]] || { echo "Invalid -d value"; exit 1; }
[[ -z "$KEY" || "$KEY" =~ ^[A-Za-z0-9_]+$ ]] || { echo "Invalid -k value"; exit 1; }

# ---------- colors (disabled when piped) ----------
if [ -t 1 ]; then
  RESET=$'\e[0m'; BOLD=$'\e[1m'; DIM=$'\e[2m'
  GREEN=$'\e[32m'; CYAN=$'\e[36m'; YELLOW=$'\e[33m'; BLUE=$'\e[34m'; MAGENTA=$'\e[35m'
else
  RESET=""; BOLD=""; DIM=""; GREEN=""; CYAN=""; YELLOW=""; BLUE=""; MAGENTA=""
fi

# ---------- helpers ----------
# Horizontal bar: make_bar COUNT MAX WIDTH  (filled part + dim track)
make_bar() {
  local cnt=$1 max=$2 width=$3
  local parts=("" "▏" "▎" "▍" "▌" "▋" "▊" "▉")
  local eighths=$(( cnt * width * 8 / max ))
  [ "$eighths" -lt 1 ] && eighths=1
  local full=$(( eighths / 8 )) rem=$(( eighths % 8 ))
  local out="" used=$full i
  for ((i=0; i<full; i++)); do out+="█"; done
  if [ "$rem" -gt 0 ]; then out+="${parts[$rem]}"; used=$((used+1)); fi
  printf '%s' "$out"
  printf '%s' "$DIM"
  for ((i=used; i<width; i++)); do printf '░'; done
  printf '%s' "$RESET"
}

# Sparkline from a list of numbers (zero shows as a dot)
sparkline() {
  local max=0 v out=""
  local chars=(▁ ▂ ▃ ▄ ▅ ▆ ▇ █)
  for v in "$@"; do (( v > max )) && max=$v; done
  for v in "$@"; do
    if (( v == 0 )); then out+="·"
    else out+="${chars[$(( v * 7 / max ))]}"; fi
  done
  printf '%s' "$out"
}

# ---------- list keys ----------
if [ "$LIST_KEYS" = true ]; then
  echo "${BOLD}JSON keys found in submissions:${RESET}"
  sudo sqlite3 "$DB_PATH" \
    "SELECT j.key, COUNT(*) FROM submissions s, json_each(s.data) j
     GROUP BY j.key ORDER BY 2 DESC;" |
  while IFS='|' read -r k c; do
    printf "  %-20s ${DIM}(%s submissions)${RESET}\n" "$k" "$c"
  done
  exit 0
fi

# ---------- group / filter ----------
if [ -z "$KEY" ]; then
  GROUP_EXPR="form"; GROUP_LABEL="Form"
else
  GROUP_EXPR="COALESCE(NULLIF(json_extract(data, '\$.$KEY'), ''), '(none)')"
  GROUP_LABEL="$KEY"
fi

WHERE="1=1"; PERIOD="All time"
if [ "$DAYS" -gt 0 ]; then
  WHERE="ts >= CAST(strftime('%s','now','-$DAYS days') AS INTEGER)"
  PERIOD="Last $DAYS days"
fi

TOTAL=$(sudo sqlite3 "$DB_PATH" "SELECT COUNT(*) FROM submissions WHERE $WHERE;")

echo
echo "${BOLD}${CYAN}╔════════════════════════════════════════════════════╗${RESET}"
printf "${BOLD}${CYAN}║${RESET}  📊 ${BOLD}Submissions by: %-31s${RESET}${BOLD}${CYAN}║${RESET}\n" "$GROUP_LABEL"
printf "${BOLD}${CYAN}║${RESET}  🗓  %-12s   📋 Total: %-20s${BOLD}${CYAN}║${RESET}\n" "$PERIOD" "$TOTAL"
echo "${BOLD}${CYAN}╚════════════════════════════════════════════════════╝${RESET}"

if [ "$TOTAL" -eq 0 ]; then
  echo " No submissions found."
  exit 0
fi

# ---------- ranked chart ----------
echo
echo "${BOLD} 🏆 Top ${LIMIT}${RESET}"
echo "${DIM} ──────────────────────────────────────────────────────────────────────${RESET}"

QUERY="SELECT $GROUP_EXPR AS grp, COUNT(*) AS cnt
       FROM submissions
       WHERE $WHERE
       GROUP BY grp
       ORDER BY cnt DESC
       LIMIT $LIMIT;"

mapfile -t ROWS < <(sudo sqlite3 -separator $'\x1f' "$DB_PATH" "$QUERY")

MAX=0
RANK=1
MEDALS=("" "🥇" "🥈" "🥉")
COLORS=("" "$GREEN" "$CYAN" "$YELLOW")

for row in "${ROWS[@]}"; do
  IFS=$'\x1f' read -r grp cnt <<< "$row"
  [ "$MAX" -eq 0 ] && MAX=$cnt

  PCT10=$(( cnt * 1000 / TOTAL ))
  PCT="$(( PCT10 / 10 )).$(( PCT10 % 10 ))"

  if [ "$RANK" -le 3 ]; then
    RANK_LABEL="${MEDALS[$RANK]}"; COLOR="${COLORS[$RANK]}"
  else
    RANK_LABEL="$(printf '#%d' "$RANK")"; COLOR="$BLUE"
  fi

  NAME="${grp:0:$NAME_W}"
  [ "${#grp}" -gt "$NAME_W" ] && NAME="${grp:0:$((NAME_W-1))}…"

  printf " %-2s %-${NAME_W}s " "$RANK_LABEL" "$NAME"
  printf '%s' "$COLOR"; make_bar "$cnt" "$MAX" "$BAR_W"; printf '%s' "$RESET"
  printf " ${BOLD}%5s${RESET} ${DIM}(%5s%%)${RESET}\n" "$cnt" "$PCT"
  RANK=$((RANK + 1))
done

# ---------- daily trend ----------
TREND_DAYS=$DAYS
[ "$TREND_DAYS" -eq 0 ] && TREND_DAYS=14
[ "$TREND_DAYS" -gt 60 ] && TREND_DAYS=60

declare -A DAYCOUNT
while IFS='|' read -r d c; do
  [ -n "$d" ] && DAYCOUNT["$d"]=$c
done < <(sudo sqlite3 "$DB_PATH" \
  "SELECT date(ts,'unixepoch','localtime'), COUNT(*) FROM submissions
   WHERE ts >= CAST(strftime('%s','now','-$TREND_DAYS days') AS INTEGER)
   GROUP BY 1;")

VALS=(); PEAK_DAY=""; PEAK=0; SUM=0
for ((i=TREND_DAYS-1; i>=0; i--)); do
  d=$(date -d "-$i days" +%F)
  c=${DAYCOUNT[$d]:-0}
  VALS+=("$c"); SUM=$((SUM + c))
  if [ "$c" -gt "$PEAK" ]; then PEAK=$c; PEAK_DAY=$d; fi
done

echo
echo "${BOLD} 📈 Daily trend (last ${TREND_DAYS} days)${RESET}"
echo "${DIM} ──────────────────────────────────────────────────────────────────────${RESET}"
printf " ${GREEN}%s${RESET}\n" "$(sparkline "${VALS[@]}")"
printf " ${DIM}%s%*s%s${RESET}\n" "$(date -d "-$((TREND_DAYS-1)) days" '+%b %d')" \
  $(( TREND_DAYS - 12 > 0 ? TREND_DAYS - 12 : 1 )) "" "$(date '+%b %d')"
AVG=$(( SUM * 10 / TREND_DAYS ))
printf " Total: ${BOLD}%s${RESET}   Avg/day: ${BOLD}%s.%s${RESET}   Peak: ${BOLD}%s${RESET}" \
  "$SUM" "$((AVG/10))" "$((AVG%10))" "$PEAK"
[ -n "$PEAK_DAY" ] && printf " ${DIM}(%s)${RESET}" "$(date -d "$PEAK_DAY" '+%b %d')"
echo

# ---------- hour-of-day heat strip ----------
HOURS=()
for h in $(seq 0 23); do HOURS[$h]=0; done
while IFS='|' read -r h c; do
  [ -n "$h" ] && HOURS[$h]=$c
done < <(sudo sqlite3 "$DB_PATH" \
  "SELECT CAST(strftime('%H',ts,'unixepoch','localtime') AS INTEGER), COUNT(*)
   FROM submissions WHERE $WHERE GROUP BY 1;")

echo
echo "${BOLD} 🕒 Activity by hour of day (server local time)${RESET}"
echo "${DIM} ──────────────────────────────────────────────────────────────────────${RESET}"
printf " ${MAGENTA}%s${RESET}\n" "$(sparkline "${HOURS[@]}")"
echo " ${DIM}0     6     12    18  23${RESET}"
echo
EOF
chmod +x ~/.local/bin/analyzeSubmissions
