#
# prplMesh DPP helpers (sources wifi.sh for R, wifi_dm, etc.)
#
[ -z "${TESTDIR}" ] || . "${TESTDIR}/../scripts/wifi.sh"

# Poll the hostapd configuration of an interface until it has the expected number
# of lines matching a basic regex, or the timeout (default 30 s) expires, then
# print the matching lines.
# In : interface name, basic regex, expected line count, timeout (optional)
# Out : the matching lines, "no match" when there is none
wait_hapd_conf_lines() {
  local conf="/tmp/${1%.*}_hapd.conf"
  local re="$2"
  local count="$3"
  local timeout="${4:-30}"
  local i=0

  while [ "$i" -lt "$timeout" ]; do
    [ "$(R "grep -c '$re' $conf")" = "$count" ] && break
    i=$((i + 1))
    sleep 1
  done

  R logger -t cram "wait_hapd_conf_lines: '$re' in $conf after ${i}s"
  R "grep '$re' $conf || echo 'no match'"
}

# Poll a data model parameter with ba-cli once a second until its value
# matches GREP_RE (default timeout 20 s).
# In : parameter path, grep regex, timeout (optional)
# Out : how long it took, or the last value on timeout
dm_wait_for_value() {
  local path="$1"
  local re="$2"
  local timeout="${3:-20}"
  local i=0
  local val=""

  while [ "$i" -lt "$timeout" ]; do
    val=$(R "ba-cli -l '${path}?'" | sed '/^$/d')
    if printf '%s\n' "$val" | grep -q -- "$re"; then
      echo "$path matched /$re/ after ${i}s"
      return 0
    fi
    i=$((i + 1))
    sleep 1
  done

  echo "$path did not match /$re/ within ${timeout}s; last value:"
  printf '%s\n' "$val"
  return 1
}
