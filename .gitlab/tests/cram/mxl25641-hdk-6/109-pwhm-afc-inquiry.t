AFC inquiry against a local HTTPS server.

The LAN client (this cram host) runs a small AFC server. The DUT must have a
WAN address; if wan has none, the demo WAN mode is applied. The server
address is the source IP of the route to TARGET_LAN_IP (the LAN client address
on the DUT LAN, for example 192.168.5.7 when the DUT br-lan is 192.168.5.1).
Device.WiFi.AFC.RequestVersion stays 1.4. That value is the AFC protocol
version inside the inquiry JSON, not the server address.

mxl25641 6 GHz is Radio.3, AccessPoint 3, 6, and 9. Country and
PowerType are already US and Indoor, so those are left alone. Standard
Power is set only after location is installed, because AFC.Enable is
rejected unless PowerType is already StandardPower.

CABundle stays Device.Security.CABundle.3. That object resolves to
/usr/share/ca-certificates/afc/ca-certificate.crt. The test backs that file up,
installs the test CA under the same name, and restores the original
when it finishes. afcd verifies this CA; curl -k does not, so a
successful curl -k does not mean afcd can complete the handshake.

Location.+ does not return instance 3. On a DUT that already has
location objects it returns the next index, for example
Device.DeviceInfo.Location.20. The add must be run without -l;
ba-cli -l Device.DeviceInfo.Location.+ prints nothing.

The setup and restore helpers are in scripts/afc.sh. Everything this test
changes is restored by the teardown steps at the end of this file.

Create R/C helpers. R must not forward stdin to the DUT: cram drives the
local shell over a pipe, and ba-cli will otherwise consume that pipe (ssh
without -n), which shows up as busybox "Unterminated quoted string" or a
cram IndexError. Prefer CRAM_REMOTE_COMMAND with ssh -n (see testbed.yml).

  $ R() { ${CRAM_REMOTE_COMMAND:-} "$@" </dev/null; }
  $ C() { ${CRAM_REMOTE_COPY:-scp -O} "$@"; }
  $ . "${TESTDIR}/../scripts/wifi.sh"
  $ . "${TESTDIR}/../scripts/afc.sh"
  $ . "${TESTDIR}/../lib/dm.sh"

  $ R logger -t cram "Starting $TESTFILE"

Check the WiFi defaults, then apply the testbed defaults, before any other
action. hostapd is expected to be stopped and prplMesh to run in gateway mode.

  $ check_wifi_defaults
  $ testbed_set_wifi_defaults

Save the AFC parameters and the 6 GHz PowerType that this test changes.

  $ afc_config_save
  AFC configuration saved

  $ afc_tmp="${CRAMTMP:-/tmp}/afc-cram-$$"
  $ mkdir -p "$afc_tmp"

Give the DUT a WAN address when it does not have one. The original WAN
settings are saved and restored at the end.

  $ afc_wan_setup
  $ wan_ip=$(afc_wan_ip)
  $ echo "dut-wan-ip=${wan_ip:-none}"
  dut-wan-ip=(none|[0-9]+(\.[0-9]+){3}) (re)

Start the local HTTPS AFC server on the LAN client. A server left by a
previous run is stopped first.

  $ afc_server_stop

  $ SERVER_IP=$(ip route get "$TARGET_LAN_IP" | awk '{for(i=1;i<=NF;i++) if($i=="src") {print $(i+1); exit}}')
  $ echo "afc-server-ip=${SERVER_IP}"
  afc-server-ip=[0-9]+(\.[0-9]+){3} (re)

  $ afc_server_start "$SERVER_IP" "$afc_tmp"
  $ python3 -c 'import ssl,urllib.request; c=ssl._create_unverified_context(); print(urllib.request.urlopen("https://127.0.0.1:8443/", context=c, timeout=5).read().decode())'
  {"status": "AFC server running"}

Bring up 6 GHz. Country and Indoor are already the DUT defaults.
prplMesh is stopped so it does not take the VAPs back.
testbed_set_wifi_defaults disables AutoChannelEnable on all radios, so
enable it again on the 6 GHz radio (Radio.3).

  $ prplmesh_stop

  $ R logger -t cram "Enable 6ghz AP"

  $ enable_ap_sync 3 1 30
  AccessPoint.\d+.Enable=1 (re)

  $ enable_ap_sync 6 1 30
  AccessPoint.\d+.Enable=1 (re)

  $ enable_ap_sync 9 1 30
  AccessPoint.\d+.Enable=1 (re)

  $ R "pgrep -x hostapd"
  [0-9]+ (re)

  $ sleep 5

Install the test CA as the file CABundle.3 already uses. Add two
Location instances without -l and keep the indexes ba-cli prints
(Location.+ with -l prints nothing, which is why the instance used to
be empty).

  $ R logger -t cram "Configure certs, location required for AFC"

  $ afc_ca_install "$afc_tmp/afc-ca.crt"
  $ R "openssl x509 -in /usr/share/ca-certificates/afc/ca-certificate.crt -noout -subject" | grep -o 'AFC Cram CA'
  AFC Cram CA
  $ C "${TESTDIR}/../scripts/afc/location-gps.xml" "root@${TARGET_LAN_IP}:/tmp/afc-gps.xml" 2>/dev/null
  $ C "${TESTDIR}/../scripts/afc/location-barometer.xml" "root@${TARGET_LAN_IP}:/tmp/afc-barometer.xml" 2>/dev/null
  $ C "${TESTDIR}/../scripts/afc/set-dataobject.sh" "root@${TARGET_LAN_IP}:/tmp/afc-set-dataobject.sh" 2>/dev/null

  $ gps_idx=$(R "ba-cli Device.DeviceInfo.Location.+" | sed -n 's/.*Device\.DeviceInfo\.Location\.\([0-9][0-9]*\)\..*/\1/p' | tail -1)
  $ sleep 0.5
  $ bar_idx=$(R "ba-cli Device.DeviceInfo.Location.+" | sed -n 's/.*Device\.DeviceInfo\.Location\.\([0-9][0-9]*\)\..*/\1/p' | tail -1)
  $ echo "gps=${gps_idx} barometer=${bar_idx}"
  gps=[0-9]+ barometer=[0-9]+ (re)

  $ set_out=$(R "sh /tmp/afc-set-dataobject.sh ${gps_idx} /tmp/afc-gps.xml" 2>&1 || true); if printf '%s\n' "$set_out" | grep -q '37.7749 -122.4194'; then echo "gps location data set"; else printf '%s\n' "$set_out"; echo "gps location data set failed"; fi
  gps location data set

  $ set_out=$(R "sh /tmp/afc-set-dataobject.sh ${bar_idx} /tmp/afc-barometer.xml" 2>&1 || true); if printf '%s\n' "$set_out" | grep -q barometricHeight; then echo "barometer location data set"; else printf '%s\n' "$set_out"; echo "barometer location data set failed"; fi
  barometer location data set
  $ R "ba-cli Device.DeviceInfo.Location.${gps_idx}.DataObject?" | grep -o '37.7749 -122.4194'
  37.7749 -122.4194

  $ R "ba-cli Device.DeviceInfo.Location.${gps_idx}.DataObject?" | grep -o 'METHOD_VALUE'
  METHOD_VALUE

  $ R "ba-cli Device.DeviceInfo.Location.${bar_idx}.DataObject?" | grep -o barometricHeight
  barometricHeight

  $ R "ba-cli Device.DeviceInfo.Location.${bar_idx}.DataObject?" | grep -o 'heightType'
  heightType

Point AFC at the local server and the new location instances. CABundle
stays Device.Security.CABundle.3. OCSP is off: this server has no OCSP
responder. OCSPEnable is protected and hidden from USP, so it is set with
ba-cli in protected mode on WiFi.AFC.
mTLS stays off (the default).

  $ R logger -t cram "Configure AFC DMs"

  $ wifi_dm "AFC.CABundle=Device.Security.CABundle.3"
  Device.WiFi.AFC.CABundle="Device.Security.CABundle.3"

  $ wifi_dm "AFC.ServerURL=https://${SERVER_IP}:8443/availableSpectrumInquiry"
  Device.WiFi.AFC.ServerURL="https://[0-9.]+:8443/availableSpectrumInquiry" (re)

  $ wifi_dm "AFC.Port=8443"
  Device.WiFi.AFC.Port=8443

  $ wifi_dm "AFC.OCSPEnable=0" "WiFi." "ba-cli" "protected"
  WiFi.AFC.OCSPEnable=0

  $ wifi_dm "AFC.MTLSEnable=0"
  Device.WiFi.AFC.MTLSEnable=0

  $ wifi_dm "AFC.Location.GPS=Device.DeviceInfo.Location.${gps_idx}."
  Device.WiFi.AFC.Location.GPS="Device.DeviceInfo.Location.[0-9]+." (re)

  $ wifi_dm "AFC.Location.Barometer=Device.DeviceInfo.Location.${bar_idx}."
  Device.WiFi.AFC.Location.Barometer="Device.DeviceInfo.Location.[0-9]+." (re)

  $ dm_radio_powertype_set 3 StandardPower
  StandardPower

Enable AFC. afcd starts only after this, then hostapd is asked to inquire.
Wait until the grant is applied, then let the 6 GHz radio select a channel
and come up. The later wifi_dm lines still record the final values.

  $ wifi_dm "AFC.Enable=1"
  Device.WiFi.AFC.Enable=1

  $ dm_wait_for_value Device.WiFi.AFC.X_PRPLWARE-COM_Status GRANT_SUCCESS 120
  Device.WiFi.AFC.X_PRPLWARE-COM_Status matched /GRANT_SUCCESS/ after * (glob)

  $ wifi_dm "Radio.3.AutoChannelEnable=1"
  Device.WiFi.Radio.3.AutoChannelEnable=1

  $ sleep 10

  $ dm_wait_for_value Device.WiFi.Radio.3.Status '^Up$' 20
  Device.WiFi.Radio.3.Status matched /^Up$/ after * (glob)

  $ wifi_dm "AFC.Stats.GrantStatus?"
  Device.WiFi.AFC.Stats.GrantStatus="Success"

  $ wifi_dm "AFC.Stats.GrantResponse?"
  Device.WiFi.AFC.Stats.GrantResponse="The request is approved by the AFC System"

  $ wifi_dm "AFC.Stats.GrantExpiryTime?"
  Device.WiFi.AFC.Stats.GrantExpiryTime=20[0-9]{2}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z (re)

  $ R "pgrep -x hostapd"
  [0-9]+ (re)

  $ wifi_dm "Radio.3.Status?"
  Device.WiFi.Radio.3.Status="Up"

  $ R "pgrep -x afcd"
  [0-9]+ (re)

  $ R "ba-cli -l Device.WiFi.AFC.Stats.AvailableSpectrumResponse? > /tmp/afc-cram-resp.out; grep -o responseCode /tmp/afc-cram-resp.out | head -1"
  responseCode

  $ grep afc-inquiry-bytes "$afc_tmp/afc-server.log" | head -1
  afc-inquiry-bytes [0-9]+ requestId=\S+ (re)

Teardown: restore everything this test changed, in reverse order. cram runs
every command even when an earlier check failed, so these steps always run.

  $ R logger -t cram "Restore AFC configuration"

  $ afc_server_stop

Disable AFC and restore the saved AFC parameters and 6 GHz PowerType, then
remove the Location instances this test added.

  $ afc_config_restore
  AFC configuration restored

  $ if [ -z "$bar_idx" ]; then echo "barometer location not created"; else R "ba-cli Device.DeviceInfo.Location.${bar_idx}.- | tail -n 1"; fi
  (Device\.DeviceInfo\.Location\.[0-9]+\.|barometer location not created) (re)

  $ if [ -z "$gps_idx" ]; then echo "gps location not created"; else R "ba-cli Device.DeviceInfo.Location.${gps_idx}.- | tail -n 1"; fi
  (Device\.DeviceInfo\.Location\.[0-9]+\.|gps location not created) (re)

Restore the original CA and remove the files copied to the DUT.

  $ afc_ca_restore
  $ R "rm -f /tmp/afc-gps.xml /tmp/afc-barometer.xml /tmp/afc-set-dataobject.sh /tmp/afc-cram-resp.out"

Restore the testbed 6 GHz radio settings and disable the 6 GHz APs.

  $ wifi_dm "Radio.3.AutoChannelEnable=0"
  Device.WiFi.Radio.3.AutoChannelEnable=0

  $ enable_ap_sync 3 0
  AccessPoint.\d+.Enable=0 (re)

  $ enable_ap_sync 6 0
  AccessPoint.\d+.Enable=0 (re)

  $ enable_ap_sync 9 0
  AccessPoint.\d+.Enable=0 (re)

Restore the WAN settings when the demo WAN mode was applied.

  $ afc_wan_restore
  wan (unchanged|restored) (re)

  $ rm -rf "$afc_tmp"

  $ prplmesh_start

  $ R logger -t cram "$TESTFILE finished!"
