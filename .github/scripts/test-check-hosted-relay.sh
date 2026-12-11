#!/usr/bin/env bash
# Tests of check-hosted-relay.sh: addresses accepted and refused, the
# variable read from the environment. No network.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
script="$here/check-hosted-relay.sh"
fail=0
accepts() {
  if "$script" "$1" > /dev/null; then echo "ok   accepts '$1'"; else echo "FAIL refuses '$1'"; fail=1; fi
}
refuses() {
  if "$script" "$1" > /dev/null; then echo "FAIL accepts '$1'"; fail=1; else echo "ok   refuses '$1'"; fi
}

accepts https://relay.example.com
accepts https://relay.example.com:8443
accepts https://a.b.example.com
accepts https://RELAY.Example.COM
accepts https://relay-1.example.com

refuses ''
refuses http://relay.example.com
refuses HTTPS://relay.example.com
refuses relay.example.com
refuses https://
refuses https://relay
refuses https://relay.example.com/
refuses https://relay.example.com/v1
refuses https://relay.example.com?x=1
refuses https://relay.example.com#x
refuses https://user@relay.example.com
refuses 'https://relay.example.com '
refuses ' https://relay.example.com'
refuses 'https://relay .example.com'
refuses $'https://relay.example.com\n'
refuses https://relay.example.com:
refuses https://relay.example.com:0
refuses https://relay.example.com:70000
refuses https://-relay.example.com
refuses https://relay..example.com
refuses https://192.0.2.1

# From the environment, as the workflow calls it.
if HC_HOSTED_RELAY=https://relay.example.com "$script" > /dev/null; then
  echo "ok   reads HC_HOSTED_RELAY"
else
  echo "FAIL does not read HC_HOSTED_RELAY"; fail=1
fi
if env -u HC_HOSTED_RELAY "$script" > /dev/null; then
  echo "FAIL accepts an unset HC_HOSTED_RELAY"; fail=1
else
  echo "ok   refuses an unset HC_HOSTED_RELAY"
fi
if HC_HOSTED_RELAY='' "$script" > /dev/null; then
  echo "FAIL accepts an empty HC_HOSTED_RELAY"; fail=1
else
  echo "ok   refuses an empty HC_HOSTED_RELAY"
fi
exit "$fail"
