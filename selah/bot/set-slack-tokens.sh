#!/usr/bin/env bash
# Paste the new Slack bot token and app token, write them on the Selah server, restart the bot.
# Usage: ./selah/bot/set-slack-tokens.sh

set -euo pipefail

HOST="${SELAH_HOST:-root@134.199.247.160}"
KEY="${SELAH_SSH_KEY:-$HOME/.ssh/do_nexus_selah_bot}"
ENV_PATH="/opt/selah/selah/bot/.env"

if [[ ! -f "$KEY" ]]; then
  echo "SSH key not found: $KEY" >&2
  exit 1
fi

echo "Paste the bot token (xoxb-...) and the app token (xapp-...)."
echo "One per line, either order. Press Enter on a blank line when done."
echo

bot=""
app=""
while IFS= read -r line; do
  line="${line#"${line%%[![:space:]]*}"}"
  line="${line%"${line##*[![:space:]]}"}"
  line="${line#export }"
  line="${line#SLACK_BOT_TOKEN=}"
  line="${line#SLACK_APP_TOKEN=}"
  line="${line#Bearer }"
  line="${line#\"}"
  line="${line%\"}"
  line="${line#\'}"
  line="${line%\'}"
  [[ -z "$line" ]] && break
  case "$line" in
    xoxb-*) bot="$line" ;;
    xapp-*) app="$line" ;;
    *) echo "Skipped a line that is not an xoxb- or xapp- token." >&2 ;;
  esac
done

if [[ -z "$bot" || -z "$app" ]]; then
  echo "Need both an xoxb- token and an xapp- token." >&2
  exit 1
fi

if [[ ! "$bot" =~ ^xoxb-[A-Za-z0-9-]+$ || ! "$app" =~ ^xapp-[A-Za-z0-9-]+$ ]]; then
  echo "A token has unexpected characters. Paste the raw token only." >&2
  exit 1
fi

bot_tail="${bot#${bot%????}}"
app_tail="${app#${app%????}}"
echo "Bot token ends in …${bot_tail}"
echo "App token ends in …${app_tail}"
echo "Writing ${ENV_PATH} on ${HOST} and restarting selah-bot."

ssh_opts=(-i "$KEY" -o IdentitiesOnly=yes -o ConnectTimeout=15 -o StrictHostKeyChecking=accept-new)

ssh "${ssh_opts[@]}" "$HOST" "umask 077; cat > '${ENV_PATH}'" <<EOF
SLACK_BOT_TOKEN=${bot}
SLACK_APP_TOKEN=${app}
EOF

ssh "${ssh_opts[@]}" "$HOST" "systemctl restart selah-bot && systemctl is-active selah-bot && journalctl -u selah-bot -n 20 --no-pager"
