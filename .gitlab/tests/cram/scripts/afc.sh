#
# AFC helpers for the pwhm AFC cram tests.
#
# Sourced after wifi.sh. The test defines R (remote command, stdin from
# /dev/null) and C (remote copy). Every setup helper saves what it changes so
# the matching restore helper, called explicitly at the end of the test, can
# put the DUT back in the state it was found in.
#

AFC_SCRIPTS_DIR="${TESTDIR}/../scripts"
AFC_SERVER_PORT=8443
AFC_DUT_CA=/usr/share/ca-certificates/afc/ca-certificate.crt
AFC_DUT_CA_BACKUP=/tmp/afc_ca.pem.cram-bak
AFC_DUT_CA_TMP=/tmp/afc-ca.crt

# Print the value of a wifi_dm read, without the PATH= prefix and quotes.
# In : wifi_dm arguments, path ending with '?'
_afc_dm_value() {
  local res
  res=$(wifi_dm "$@") || return 1
  case "$res" in
    *=*) ;;
    *) return 1 ;;
  esac
  printf '%s\n' "$res" | sed -n '1{s/^[^=]*=//; s/^"\(.*\)"$/\1/; p;}'
}

# wifi_dm set that prints the wifi_dm output only when it fails.
# In : wifi_dm arguments
_afc_dm_set() {
  local res
  res=$(wifi_dm "$@") && return 0
  printf '%s\n' "$res"
  return 1
}

# Print the value of a ubus-cli parameter.
# In : parameter path
_afc_ubus_value() {
  R "ubus-cli -l '${1}?'" | sed '/^$/d' | head -n 1
}

# Set a ubus-cli string parameter. A successful set stays quiet. A failed set
# prints the ubus-cli output so the cram diff shows the error. The WAN helpers
# still continue, and afc_wan_ip reports whether an address appeared.
# In : parameter path, value
_afc_ubus_set() {
  local res
  res=$(R "ubus-cli '${1}=\"${2}\"' 2>&1") && return 0
  printf '%s\n' "${res:-ubus-cli set ${1} failed}"
  return 1
}

# Save the AFC parameters and the 6 GHz PowerType that the AFC test changes.
# Out : "AFC configuration saved", or the parameter that could not be read
afc_config_save() {
  AFC_CONFIG_SAVED=0
  AFC_ORIG_ENABLE=$(_afc_dm_value "AFC.Enable?") || { echo "cannot read AFC.Enable"; return 1; }
  AFC_ORIG_SERVER_URL=$(_afc_dm_value "AFC.ServerURL?") || { echo "cannot read AFC.ServerURL"; return 1; }
  AFC_ORIG_PORT=$(_afc_dm_value "AFC.Port?") || { echo "cannot read AFC.Port"; return 1; }
  AFC_ORIG_CABUNDLE=$(_afc_dm_value "AFC.CABundle?") || { echo "cannot read AFC.CABundle"; return 1; }
  AFC_ORIG_MTLS=$(_afc_dm_value "AFC.MTLSEnable?") || { echo "cannot read AFC.MTLSEnable"; return 1; }
  AFC_ORIG_OCSP=$(_afc_dm_value "AFC.OCSPEnable?" "WiFi." "ba-cli" "protected") || {
    echo "cannot read AFC.OCSPEnable"
    return 1
  }
  AFC_ORIG_GPS=$(_afc_dm_value "AFC.Location.GPS?") || { echo "cannot read AFC.Location.GPS"; return 1; }
  AFC_ORIG_BAROMETER=$(_afc_dm_value "AFC.Location.Barometer?") || {
    echo "cannot read AFC.Location.Barometer"
    return 1
  }
  AFC_ORIG_POWERTYPE=$(dm_radio_powertype_get 3)
  if [ -z "$AFC_ORIG_POWERTYPE" ]; then
    echo "cannot read Radio.3.PowerType"
    return 1
  fi
  AFC_CONFIG_SAVED=1
  echo "AFC configuration saved"
}

# Restore what afc_config_save saved. AFC is disabled first, and its Enable
# value is restored last, once PowerType and ServerURL allow it again.
# Out : "AFC configuration restored", or the failing wifi_dm output
afc_config_restore() {
  local failed=0

  if [ "${AFC_CONFIG_SAVED:-0}" != 1 ]; then
    echo "AFC configuration was not saved"
    return 1
  fi

  _afc_dm_set "AFC.Enable=0" || failed=1
  if [ "$(dm_radio_powertype_set 3 "$AFC_ORIG_POWERTYPE")" != "$AFC_ORIG_POWERTYPE" ]; then
    echo "cannot restore Radio.3.PowerType=${AFC_ORIG_POWERTYPE}"
    failed=1
  fi
  _afc_dm_set "AFC.ServerURL=\"${AFC_ORIG_SERVER_URL}\"" || failed=1
  _afc_dm_set "AFC.Port=${AFC_ORIG_PORT}" || failed=1
  _afc_dm_set "AFC.CABundle=\"${AFC_ORIG_CABUNDLE}\"" || failed=1
  _afc_dm_set "AFC.MTLSEnable=${AFC_ORIG_MTLS}" || failed=1
  _afc_dm_set "AFC.OCSPEnable=${AFC_ORIG_OCSP}" "WiFi." "ba-cli" "protected" || failed=1
  _afc_dm_set "AFC.Location.GPS=\"${AFC_ORIG_GPS}\"" || failed=1
  _afc_dm_set "AFC.Location.Barometer=\"${AFC_ORIG_BAROMETER}\"" || failed=1
  _afc_dm_set "AFC.Enable=${AFC_ORIG_ENABLE}" || failed=1

  if [ "$failed" -ne 0 ]; then
    echo "AFC configuration restore failed"
    return 1
  fi
  AFC_CONFIG_SAVED=0
  echo "AFC configuration restored"
}

# Print the DUT wan IPv4 address, nothing when wan has none.
afc_wan_ip() {
  R "ip -4 -o addr show dev wan 2>/dev/null | awk '{print \$4}' | sed 's#/.*##' | head -1" || true
}

# Give the DUT a wan address with the demo WAN mode when wan has none.
# The original values are saved for afc_wan_restore.
afc_wan_setup() {
  AFC_WAN_CHANGED=0
  if [ -n "$(afc_wan_ip)" ]; then
    return 0
  fi

  AFC_ORIG_BRIDGE_PORT_LL=$(_afc_ubus_value Device.Bridging.Bridge.lan.Port.2.LowerLayers)
  AFC_ORIG_LINK_LL=$(_afc_ubus_value Device.Ethernet.Link.2.LowerLayers)
  AFC_ORIG_WAN_PHYREF=$(_afc_ubus_value WANManager.WAN.demo_wanmode.PhysicalReference)
  AFC_ORIG_WANMODE=$(_afc_ubus_value WANManager.WANMode)
  AFC_WAN_CHANGED=1

  _afc_ubus_set Device.Bridging.Bridge.lan.Port.2.LowerLayers ""
  _afc_ubus_set Device.Ethernet.Link.2.LowerLayers "Device.Ethernet.Interface.2."
  _afc_ubus_set WANManager.WAN.demo_wanmode.PhysicalReference "Device.Ethernet.Interface.2"
  _afc_ubus_set WANManager.WANMode "demo_wanmode"
  sleep 8
}

# Undo afc_wan_setup, in reverse order.
# Out : "wan restored" when the demo WAN mode was applied, "wan unchanged" otherwise
afc_wan_restore() {
  if [ "${AFC_WAN_CHANGED:-0}" != 1 ]; then
    echo "wan unchanged"
    return 0
  fi

  _afc_ubus_set WANManager.WANMode "$AFC_ORIG_WANMODE"
  _afc_ubus_set WANManager.WAN.demo_wanmode.PhysicalReference "$AFC_ORIG_WAN_PHYREF"
  _afc_ubus_set Device.Ethernet.Link.2.LowerLayers "$AFC_ORIG_LINK_LL"
  _afc_ubus_set Device.Bridging.Bridge.lan.Port.2.LowerLayers "$AFC_ORIG_BRIDGE_PORT_LL"
  AFC_WAN_CHANGED=0
  sleep 8
  echo "wan restored"
}

# Create a one-day CA and a server certificate for SERVER_IP, then start the
# local HTTPS AFC server on the LAN client.
# In : server IP, work directory (gets afc-ca.crt and afc-server.log)
# Out : empty on success, the failing step otherwise
afc_server_start() {
  local ip="$1"
  local dir="$2"

  sed "s/@SERVER_IP@/${ip}/g" "${AFC_SCRIPTS_DIR}/afc/openssl.cnf.in" > "$dir/openssl.cnf"

  openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout "$dir/afc-ca.key" -out "$dir/afc-ca.crt" \
    -subj "/CN=AFC Cram CA" -days 1 \
    -addext basicConstraints=critical,CA:TRUE \
    -addext keyUsage=critical,keyCertSign,cRLSign >/dev/null 2>&1 || {
      echo "cannot create the AFC test CA"
      return 1
    }

  openssl req -new -newkey rsa:2048 -nodes \
    -keyout "$dir/afc-server.key" -out "$dir/afc-server.csr" \
    -subj "/CN=${ip}" >/dev/null 2>&1 || {
      echo "cannot create the AFC server CSR"
      return 1
    }

  openssl x509 -req -in "$dir/afc-server.csr" \
    -CA "$dir/afc-ca.crt" -CAkey "$dir/afc-ca.key" -CAcreateserial \
    -out "$dir/afc-server.crt" -days 1 \
    -extfile "$dir/openssl.cnf" -extensions v3_srv >/dev/null 2>&1 || {
      echo "cannot sign the AFC server certificate"
      return 1
    }

  python3 "${AFC_SCRIPTS_DIR}/afc_https_server.py" \
    --cert "$dir/afc-server.crt" --key "$dir/afc-server.key" \
    --port "$AFC_SERVER_PORT" >"$dir/afc-server.log" 2>&1 &
  AFC_SERVER_PID=$!
  sleep 1
}

# Stop the local AFC server, including one left by a previous run.
afc_server_stop() {
  if [ -n "${AFC_SERVER_PID:-}" ]; then
    kill "$AFC_SERVER_PID" 2>/dev/null || true
    wait "$AFC_SERVER_PID" 2>/dev/null || true
    AFC_SERVER_PID=""
  fi
  pkill -f afc_https_server.py 2>/dev/null || true
}

# Replace the DUT AFC CA file with a local CA. The original file is backed up
# once: a backup left by an interrupted run already holds the original.
# In : local CA file
afc_ca_install() {
  R "[ -f $AFC_DUT_CA_BACKUP ] || cp $AFC_DUT_CA $AFC_DUT_CA_BACKUP" || {
    echo "cannot back up $AFC_DUT_CA"
    return 1
  }
  C "$1" "root@${TARGET_LAN_IP}:${AFC_DUT_CA_TMP}" 2>/dev/null || {
    echo "cannot copy the AFC test CA to the DUT"
    return 1
  }
  R "cp $AFC_DUT_CA_TMP $AFC_DUT_CA"
}

# Put the original DUT AFC CA file back and remove the copied test CA.
afc_ca_restore() {
  R "if [ -f $AFC_DUT_CA_BACKUP ]; then mv $AFC_DUT_CA_BACKUP $AFC_DUT_CA; fi; rm -f $AFC_DUT_CA_TMP"
}
