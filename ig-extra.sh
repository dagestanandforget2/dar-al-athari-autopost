#!/usr/bin/env bash
# Usage: ./ig-extra.sh
# Asks GitHub to draw one extra book story for Instagram only (the third book of the day).
# It writes today's New York date into ig-request/request.txt; that push starts the
# "Post a book" workflow in Instagram-only mode, which queues the story in ig-pending/.
# Safe to run twice: a second run on the same day does nothing.
set -euo pipefail
cd "$(dirname "$0")"
today="$(TZ=America/New_York date +%Y-%m-%d)"
f="ig-request/request.txt"
git pull -q --rebase origin main || true
if [ -f "$f" ] && [ "$(tr -d '[:space:]' < "$f")" = "$today" ]; then
  echo "Already requested today"
  exit 0
fi
mkdir -p ig-request
printf '%s\n' "$today" > "$f"
git add "$f"
git -c user.name="dar-al-athari-tasks" -c user.email="autopost-bot@users.noreply.github.com" commit -q -m "ig story: request the extra book for $today"
for i in 1 2 3 4; do
  git push -q origin HEAD:main && { echo "Extra story requested for $today"; exit 0; }
  git pull -q --rebase origin main || true
  sleep 3
done
echo "Could not push the request" >&2
exit 1
