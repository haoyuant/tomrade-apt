#!/usr/bin/env bash
# test.sh <file.deb | repository | install-command>: installs Tomrade on this throwaway Debian or Ubuntu, as root,
# then starts it as an ordinary user and waits for its MCP server to answer.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
here="$(cd "$(dirname "$0")/.." && pwd)"

apt-get update -qq
apt-get install -qqy ca-certificates curl xvfb dbus procps imagemagick > /dev/null
case "$1" in
  *.deb) apt-get install -qqy "$(realpath "$1")" > /dev/null ;;
  repository)
    install -Dm644 "$here/tomrade.asc" /etc/apt/keyrings/tomrade.asc
    install -m644 "$here/tomrade.sources" /etc/apt/sources.list.d/tomrade.sources
    apt-get update
    apt-get install -qqy tomrade > /dev/null ;;
  install-command) curl -fsSL https://tomrade.com/apt.sh | sh ;;
esac
installed="$(dpkg-query -W -f '${Version}' tomrade)"
echo "Installed $installed"
[ -z "${EXPECT:-}" ] || [ "$installed" = "$EXPECT" ] || { echo "Expected $EXPECT" >&2; exit 1; }
[ "$(stat -c '%U %a' /opt/Tomrade/chrome-sandbox)" = "root 4755" ] || { echo "chrome-sandbox is not setuid root" >&2; exit 1; }
missing="$(ldd /opt/Tomrade/tomrade | grep 'not found' || true)"
[ -z "$missing" ] || { echo "$missing" >&2; exit 1; }

useradd -m tester
log="$(mktemp)"; chmod 666 "$log"
Xvfb :99 -screen 0 1280x900x24 -ac > /dev/null 2>&1 &
# A clean environment, as a login gives; a dead address for analytics, since a test run is nobody's usage.
runuser -u tester -- env -i PATH=/usr/local/bin:/usr/bin:/bin HOME=/home/tester USER=tester LANG=C.UTF-8 DISPLAY=:99 \
  TOMRADE_ANALYTICS_URL=http://127.0.0.1:9 TOMRADE_ANALYTICS_URL_CN=http://127.0.0.1:9 TOMRADE_ANALYTICS_URL_GLOBAL=http://127.0.0.1:9 \
  dbus-run-session -- /opt/Tomrade/tomrade > "$log" 2>&1 &
for _ in $(seq 60); do
  code="$(curl -s -o /dev/null -m 2 -w '%{http_code}' http://127.0.0.1:19090/mcp || true)"
  if [ "$code" != 000 ]; then
    # Long enough for the splash to give way to the main window.
    sleep 12
    [ -z "${SCREENSHOT:-}" ] || import -display :99 -window root "$SCREENSHOT"
    pgrep -u tester -f 'type=renderer' > /dev/null || { echo "No window came up" >&2; tail -n 40 "$log" >&2; exit 1; }
    if pgrep -u tester -f 'no-sandbox' > /dev/null; then echo "The app runs without its sandbox" >&2; exit 1; fi
    pkill -u tester -x tomrade || true
    sleep 2
    apt-get remove -qqy tomrade > /dev/null
    [ ! -e /opt/Tomrade ] || { echo "/opt/Tomrade is left behind" >&2; exit 1; }
    echo "Started (MCP answered $code) and removed."
    exit 0
  fi
  sleep 1
done
echo "Tomrade did not start" >&2
tail -n 60 "$log" >&2
exit 1
