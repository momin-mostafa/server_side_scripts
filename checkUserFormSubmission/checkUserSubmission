#!/bin/bash

DB_PATH="/opt/thryvo-forms/forms.db"
LIMIT=10
SHOW_EMAIL=false

while getopts "en:" opt; do
  case $opt in
    e) SHOW_EMAIL=true ;;
    n) LIMIT="$OPTARG" ;;
    *) echo "Usage: checkUserSubmission [-e] [-n limit] [limit]"; exit 1 ;;
  esac
done

# Support passing limit directly without -n (e.g., checkUserSubmission 25)
shift $((OPTIND - 1))
LIMIT=${1:-$LIMIT}

TOTAL=$(sudo sqlite3 "$DB_PATH" "SELECT COUNT(*) FROM submissions;")

echo "=================================================="
echo " 📋 Total Submissions: $TOTAL"
echo "=================================================="

QUERY="SELECT id, ts, form, json_extract(data, '$.email'), data 
       FROM submissions 
       ORDER BY id DESC 
       LIMIT $LIMIT;"

sudo sqlite3 -separator $'\x1f' "$DB_PATH" "$QUERY" | while IFS=$'\x1f' read -r id ts form email data; do
  FRIENDLY_DATE=$(date -d "@$ts" "+%b %d, %Y at %I:%M %p" 2>/dev/null || echo "$ts")

  echo "[$id] $form  •  $FRIENDLY_DATE"
  
  if [ "$SHOW_EMAIL" = true ]; then
    printf "    %-10s : %s\n" "Email" "${email:-N/A}"
  else
    sudo sqlite3 -separator $'\x1f' "$DB_PATH" "SELECT key, value FROM json_each('$data');" | while IFS=$'\x1f' read -r k v; do
      LABEL="$(tr '[:lower:]' '[:upper:]' <<< "${k:0:1}")${k:1}"
      printf "    %-10s : %s\n" "$LABEL" "$v"
    done
  fi
  echo "--------------------------------------------------"
done

