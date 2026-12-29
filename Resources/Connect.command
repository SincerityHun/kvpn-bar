#!/bin/zsh
set -eu
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
cli="${0:A:h}/../MacOS/kvpnctl"
case "${0:t}" in
    Attach.command) exec "$cli" attach ;;
    Manual.command) exec "$cli" connect -d --no-auto-sms ;;
    Connect.command) exec "$cli" connect -d ;;
    *) exit 2 ;;
esac
