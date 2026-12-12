#!/usr/bin/env bash
# Usage: ./report.sh <automation> <status> "short details"
# Example: ./report.sh daily_video success "Noon TikTok video published"
# Tells the Shelf Locator dashboard how an automation run went. The push starts the
# "Dashboard reports" workflow, which holds the secret and sends it within about a minute.
#
# Status: success, failed or skipped. For trial_reels only: waiting, scheduled, published,
# failed or skipped, and two optional texts passed as environment variables:
#   SUMMARY="how the reels are performing (up to 1,500 characters)"
#   CHANGE="what the formula changed to and why (up to 500 characters)"
#   SUMMARY="..." CHANGE="..." ./report.sh trial_reels waiting "Batch for Nov 20 sent"
#
# For meta_ads and google_ads (the weekly ads report; status success, failed or skipped):
#   SUMMARY="the week's numbers in plain words (up to 1,500 characters, line breaks kept)"
#   CHANGE="what to do with the ads, shown as 'What I'd do' (up to 500 characters)"
#   METRICS='{"spend_7d": 34.37, "purchases_7d": 7, "roas_7d": 12.86}'
# METRICS is a JSON object of numbers. Allowed keys: spend_7d, spend_28d, purchases_7d,
# purchases_28d, value_7d, value_28d, roas_7d, roas_28d, cost_per_purchase_28d.
# Leave a key out when the figure is unknown; never send 0 for "unknown".
#
# This repo is public: never put names, emails, tokens or customer data in any of the text.
set -euo pipefail
cd "$(dirname "$0")"
automation="${1:?usage: ./report.sh <automation> <status> \"details\"}"
status="${2:?status is required}"
details="${3:-}"
[[ "$automation" =~ ^[a-z][a-z0-9_]{1,39}$ ]] || { echo "automation must be lowercase letters, digits and underscores" >&2; exit 2; }
if [ "$automation" = "trial_reels" ]; then
  case "$status" in waiting|scheduled|published|failed|skipped) ;; *) echo "trial_reels status must be waiting, scheduled, published, failed or skipped" >&2; exit 2;; esac
else
  case "$status" in success|failed|skipped) ;; *) echo "status must be success, failed or skipped" >&2; exit 2;; esac
  case "$automation" in
    meta_ads|google_ads) ;;
    *) if [ -n "${SUMMARY:-}" ] || [ -n "${CHANGE:-}" ]; then echo "SUMMARY and CHANGE are only for trial_reels, meta_ads and google_ads" >&2; exit 2; fi;;
  esac
fi
case "$automation" in
  meta_ads|google_ads) ;;
  *) if [ -n "${METRICS:-}" ]; then echo "METRICS is only for meta_ads and google_ads" >&2; exit 2; fi;;
esac
f="reports/$(date -u +%Y%m%d-%H%M%S)-$RANDOM.json"
AUTOMATION="$automation" STATUS="$status" DETAILS="$details" python3 -c '
import json, os, sys
d = {"automation": os.environ["AUTOMATION"], "status": os.environ["STATUS"],
     "details": os.environ["DETAILS"][:300]}
s, c = os.environ.get("SUMMARY", "").strip(), os.environ.get("CHANGE", "").strip()
if s: d["summary"] = s[:1500]
if c: d["change"] = c[:500]
m = os.environ.get("METRICS", "").strip()
if m:
    allowed = {"spend_7d", "spend_28d", "purchases_7d", "purchases_28d", "value_7d",
               "value_28d", "roas_7d", "roas_28d", "cost_per_purchase_28d"}
    try:
        obj = json.loads(m)
    except ValueError:
        sys.exit("METRICS must be a JSON object")
    if not isinstance(obj, dict):
        sys.exit("METRICS must be a JSON object")
    bad = [k for k, v in obj.items()
           if k not in allowed or isinstance(v, bool) or not isinstance(v, (int, float))]
    if bad:
        sys.exit("METRICS: not an allowed key with a number: " + ", ".join(bad))
    if obj: d["metrics"] = obj
json.dump(d, sys.stdout, ensure_ascii=False)
' > "$f" || { rm -f "$f"; exit 2; }
git add "$f"
git -c user.name="dar-al-athari-tasks" -c user.email="autopost-bot@users.noreply.github.com" commit -q -m "report: queue $automation $status"
for i in 1 2 3 4; do
  git push -q origin HEAD:main && { echo "Report queued: $f"; exit 0; }
  git pull -q --rebase origin main || true
  sleep 3
done
echo "Could not push the report" >&2
exit 1
