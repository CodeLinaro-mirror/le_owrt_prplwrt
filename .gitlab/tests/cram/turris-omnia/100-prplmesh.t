Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check that wireless has desired configuration and state after boot:

  $ R "ba-cli -j -l 'WiFi.SSID.*.?0' | jsonfilter -e @[0]'[*].SSID' -e @[0]'[*].Status' | sort"
  Dormant
  Dormant
  Down
  Down
  Down
  Down
  PWHM_SSID2
  PWHM_SSID5
  prplOS
  prplOS
  prplOS-guest
  prplOS-guest

  $ R "pgrep -f 'hostapd -ddt'"
  [1]

  $ R "ba-cli -l list | sed 's/\\.$//' | grep hostapd."
  [1]

Restart prplmesh:

  $ R logger -t cram "Restart prplmesh"

  $ R "ba-cli X_PRPLWARE-COM_ProcessManager.PrplMesh.ManagementMode=Multi-AP-Controller-and-Agent"  > /dev/null
  $ R "ba-cli -l X_PRPLWARE-COM_ProcessManager.PrplMesh.Enable=1" | tr -d '\n'
  1 (no-eol)

  $ R "i=60; while ! ba-cli 'X_PRPLWARE-COM_WiFiController.Network.Device.1.?0' 2>/dev/null | grep -q '^X_PRPLWARE-COM_WiFiController\.Network\.Device\.1\.'; do i=\$((i - 1)); [ \"\$i\" -gt 0 ] || exit 1; sleep 1; done"


Start wireless:

  $ R logger -t cram "Start wireless"

  $ R "ba-cli -j -l 'WiFi.AccessPoint.1.Enable=1' | sed '/^$/d'"
  [{"WiFi.AccessPoint.1.":{"Enable":1}}]

  $ sleep 10

  $ R "i=15 ; while [ \$i -gt 1 ]; do ba-cli -l 'WiFi.SSID.1.Status?'| grep -q Up && echo 'SSID.1 Up' && i=0 ; i=\$(( i-1 )); sleep 2 ; done"
  SSID.1 Up

  $ R "ba-cli -j -l 'WiFi.AccessPoint.2.Enable=1' | sed '/^$/d'"
  [{"WiFi.AccessPoint.2.":{"Enable":1}}]

  $ sleep 10

  $ R "i=15 ; while [ \$i -gt 1 ]; do ba-cli -l 'WiFi.SSID.2.Status?'| grep -q Up && echo 'SSID.2 Up' && i=0 ; i=\$(( i-1 )); sleep 2 ; done"
  SSID.2 Up

  $ R "ba-cli -j -l 'WiFi.AccessPoint.3.Enable=1' | sed '/^$/d'"
  [{"WiFi.AccessPoint.3.":{"Enable":1}}]

  $ sleep 10

  $ R "i=15 ; while [ \$i -gt 1 ]; do ba-cli -l 'WiFi.SSID.3.Status?'| grep -q Up && echo 'SSID.3 Up' && i=0 ; i=\$(( i-1 )); sleep 2 ; done"
  SSID.3 Up

  $ R "ba-cli -j -l 'WiFi.AccessPoint.4.Enable=1' | sed '/^$/d'"
  [{"WiFi.AccessPoint.4.":{"Enable":1}}]

  $ sleep 10

  $ R "i=15 ; while [ \$i -gt 1 ]; do ba-cli -l 'WiFi.SSID.4.Status?'| grep -q Up && echo 'SSID.4 Up' && i=0 ; i=\$(( i-1 )); sleep 2 ; done"
  SSID.4 Up

Check that hostapd is operating as expected:

  $ R logger -t cram "Check that hostapd is operating after reboot"
  $ R "ps axw" | sed -nE 's/.*(hostapd.*)/\1/p' | head -3 | LC_ALL=C sort
  hostapd -ddt /tmp/wlan0_hapd.conf
  hostapd -ddt /tmp/wlan1_hapd.conf

  $ R "ba-cli -l list | sed 's/\\.$//' | grep hostapd. | sort"
  hostapd.wlan0.1
  hostapd.wlan0.2
  hostapd.wlan1.1
  hostapd.wlan1.2

Check that wireless is operating:

  $ R "ba-cli -j -l 'WiFi.SSID.*.?0' | jsonfilter -e @[0]'[*].SSID' -e @[0]'[*].Status' | sort"
  Dormant
  Dormant
  PWHM_SSID2
  PWHM_SSID5
  Up
  Up
  Up
  Up
  prplOS
  prplOS
  prplOS-guest
  prplOS-guest

  $ R "iw dev | grep -e Interface -e ssid | tr -d '\t' | sort"
  Interface wlan0
  Interface wlan0.1
  Interface wlan0.2
  Interface wlan1
  Interface wlan1.1
  Interface wlan1.2
  Interface wlan1p0
  ssid prplOS
  ssid prplOS
  ssid prplOS-guest
  ssid prplOS-guest

Check that prplmesh processes are running:

  $ R logger -t cram "Check that prplmesh processes are running"
  $ R "ba-cli -l X_PRPLWARE-COM_ProcessManager.PrplMesh.Status?" | tr -d '\n'
  Active (no-eol)

Check that prplmesh is operational:

  $ R logger -t cram "Check that prplmesh is operational"
  $ R "/opt/prplmesh/bin/prplmesh_cli -c status -o pretty" | sed 's/\t/        /g'
  Mode: Agent+Controller
  Controller:
          bridge MAC: [0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2} (re)
          1 agent(s) connected
  Agent:
          MAC address: [0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2}:[0-9A-F]{2} (re)
          management mode: Multi-AP-Controller-and-Agent
          fronthaul ifaces: wlan0,wlan1
          current state: OPERATIONAL
          best state: OPERATIONAL
          controller connected: true
          Fronthaul:
                  interface: wlan0
                  current state: OPERATIONAL
                  best state: OPERATIONAL
          Fronthaul:
                  interface: wlan1
                  current state: OPERATIONAL
                  best state: OPERATIONAL

Check that prplmesh is in operational state:

  $ R logger -t cram "Check that prplmesh is in operational state"
  $ R "/opt/prplmesh/bin/beerocks_cli -c bml_conn_map" | egrep '(wlan|OK)' | sed -E "s/.*: (wlan[0-9.]+) .*/\1/" | LC_ALL=C sort
  bml_connect: return value is: BML_RET_OK, Success status
  bml_disconnect: return value is: BML_RET_OK, Success status
  bml_nw_map_query: return value is: BML_RET_OK, Success status
  wlan0
  wlan0.0
  wlan0.1
  wlan1
  wlan1.0
  wlan1.1

Disable wireless:

  $ R logger -t cram "Stop wireless"

  $ R "ba-cli -j -l 'WiFi.AccessPoint.4.Enable=0' | sed '/^$/d'"
  [{"WiFi.AccessPoint.4.":{"Enable":0}}]

  $ sleep 10

  $ R "i=15 ; while [ \$i -gt 1 ]; do ba-cli -l 'WiFi.SSID.4.Status?'| grep -q Down && echo 'SSID.4 Down' && i=0 ; i=\$(( i-1 )); sleep 2 ; done"
  SSID.4 Down

  $ R "ba-cli -j -l 'WiFi.AccessPoint.3.Enable=0' | sed '/^$/d'"
  [{"WiFi.AccessPoint.3.":{"Enable":0}}]

  $ sleep 10

  $ R "i=15 ; while [ \$i -gt 1 ]; do ba-cli -l 'WiFi.SSID.3.Status?'| grep -q Down && echo 'SSID.3 Down' && i=0 ; i=\$(( i-1 )); sleep 2 ; done"
  SSID.3 Down

  $ R "ba-cli -j -l 'WiFi.AccessPoint.2.Enable=0' | sed '/^$/d'"
  [{"WiFi.AccessPoint.2.":{"Enable":0}}]

  $ sleep 10

  $ R "i=15 ; while [ \$i -gt 1 ]; do ba-cli -l 'WiFi.SSID.2.Status?'| grep -q Down && echo 'SSID.2 Down' && i=0 ; i=\$(( i-1 )); sleep 2 ; done"
  SSID.2 Down

  $ R "ba-cli -j -l 'WiFi.AccessPoint.1.Enable=0' | sed '/^$/d'"
  [{"WiFi.AccessPoint.1.":{"Enable":0}}]

  $ sleep 10

  $ R "i=15 ; while [ \$i -gt 1 ]; do ba-cli -l 'WiFi.SSID.1.Status?'| grep -q Down && echo 'SSID.1 Down' && i=0 ; i=\$(( i-1 )); sleep 2 ; done"
  SSID.1 Down

Check that wireless is disabled:

  $ R "ba-cli -j -l 'WiFi.SSID.*.?0' | jsonfilter -e @[0]'[*].SSID' -e @[0]'[*].Status' | sort"
  Dormant
  Dormant
  Down
  Down
  Down
  Down
  PWHM_SSID2
  PWHM_SSID5
  prplOS
  prplOS
  prplOS-guest
  prplOS-guest

  $ R "pgrep -f 'hostapd -ddt'"
  [1]
