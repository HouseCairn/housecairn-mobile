#!/usr/bin/env bash
# Checks the address of the hosted relay that a distributed build carries as
# its default (`--dart-define=HC_HOSTED_RELAY=…`, lib/version.dart,
# docs/adr/0006-subscription.md). It comes from the repository variable
# HC_HOSTED_RELAY and is never written in the repository.
#
#   check-hosted-relay.sh             reads $HC_HOSTED_RELAY; exit 0 when it is
#                                     a valid address, 1 otherwise (with a
#                                     GitHub error annotation)
#   check-hosted-relay.sh <address>   same, on the argument (used by the tests)
#
# Valid: `https://`, a host name with at least one dot (not an IP address),
# an optional port, and
# nothing else: no path (not even a trailing `/`), no user name, no query, no
# fragment, no space. Empty is refused: a distributed build never ships
# without a default relay. Tests: test-check-hosted-relay.sh.
set -euo pipefail

if [ "$#" -gt 1 ]; then
  echo "usage: check-hosted-relay.sh [address]" >&2
  exit 2
fi
if [ "$#" -eq 1 ]; then
  address=$1
else
  address=${HC_HOSTED_RELAY-}
fi

fail() {
  echo "::error::HC_HOSTED_RELAY: $1"
  exit 1
}

[ -n "$address" ] || fail "the repository variable HC_HOSTED_RELAY is empty or not set; a distributed build needs the address of the hosted relay (https://relay.example.com)"
case "$address" in
  *[[:space:]]*) fail "the address holds a space or a line break" ;;
esac
label='[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?'
pattern="^https://(${label}\\.)+${label}(:[0-9]{1,5})?\$"
if ! [[ "$address" =~ $pattern ]]; then
  fail "not an address of the form https://host[:port], without a path, user name, query or fragment"
fi
host=${address#https://}
host=${host%%:*}
if [[ "${host##*.}" =~ ^[0-9]+$ ]]; then
  fail "the host is an IP address; the hosted relay is reached by its name"
fi
if [[ "$address" =~ :([0-9]+)$ ]]; then
  port=$((10#${BASH_REMATCH[1]}))
  if [ "$port" -lt 1 ] || [ "$port" -gt 65535 ]; then
    fail "the port is out of range"
  fi
fi
echo "HC_HOSTED_RELAY is a valid address: $address"
