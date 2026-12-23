#!/usr/bin/env bash
# test.sh <file.deb | repository | install-command>: installs Tomrade on this throwaway Debian or Ubuntu, as root,
# then starts it as an ordinary user and waits for its MCP server to answer.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
here="$(cd "$(dirname "$0")/.." && pwd)"

apt-get update -qq
apt-get install -qqy ca-certificates curl xvfb xauth dbus > /dev/null
case "$1" in
  *.deb) apt-get install -qqy "$(realpath "$1")" > /dev/null ;;
  repository)
    install -Dm644 "$here/tomrade.asc" /etc/apt/keyrings/tomrade.asc
    install -m644 "$here/tomrade.sources" /etc/apt/sources.list.d/tomrade.sources
    apt-get update
    apt-get install -qqy tomrade > /dev/null ;;
  install-command) curl -fsSL https://tomrade.com/apt.sh | sh ;;
esac
dpkg-query -W tomrade
missing="$(ldd /opt/Tomrade/tomrade | grep 'not found' || true)"
[ -z "$missing" ] || { echo "$missing" >&2; exit 1; }

useradd -m tester
log="$(mktemp)"; chmod 666 "$log"
# A dead address for analytics: a test run is nobody's usage.
runuser -u tester -- env HOME=/home/tester TOMRADE_ANALYTICS_URL=http://127.0.0.1:9 TOMRADE_ANALYTICS_URL_CN=http://127.0.0.1:9 TOMRADE_ANALYTICS_URL_GLOBAL=http://127.0.0.1:9 \
  dbus-run-session -- xvfb-run -a /opt/Tomrade/tomrade > "$log" 2>&1 &
for _ in $(seq 60); do
  code="$(curl -s -o /dev/null -m 2 -w '%{http_code}' http://127.0.0.1:19090/mcp || true)"
  if [ "$code" != 000 ]; then
    sleep 3
    pgrep -u tester -f 'type=renderer' > /dev/null || { echo "No window came up" >&2; tail -n 40 "$log" >&2; exit 1; }
    pkill -u tester -x tomrade || true
    sleep 2
    apt-get remove -qqy tomrade > /dev/null
    [ ! -e /opt/Tomrade ] || { echo "/opt/Tomrade is left behind" >&2; exit 1; }
    echo "Installed, started (MCP answered $code) and removed."
    exit 0
  fi
  sleep 1
done
echo "Tomrade did not start" >&2
tail -n 60 "$log" >&2
exit 1
