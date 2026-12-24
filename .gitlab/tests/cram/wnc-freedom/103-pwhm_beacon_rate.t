Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ . "${TESTDIR}/../scripts/wifi.sh"
  $ R logger -t cram "Starting $TESTFILE"

  $ check_wifi_defaults
  $ testbed_set_wifi_defaults

  $ prplmesh_stop

Get the interface names of the access points used in the test:

  $ ap1_itf=$(wifi_dm "AccessPoint.1.SSIDReference+.Name?" | cut -d'"' -f2)
  $ ap3_itf=$(wifi_dm "AccessPoint.3.SSIDReference+.Name?" | cut -d'"' -f2)
  $ ap4_itf=$(wifi_dm "AccessPoint.4.SSIDReference+.Name?" | cut -d'"' -f2)
  $ ap5_itf=$(wifi_dm "AccessPoint.5.SSIDReference+.Name?" | cut -d'"' -f2)

#########################
# C1 : Check defaults   #
#########################

Check that all VAPs default to Auto:

  $ R logger -t cram "Check default beacon rate configuration"

  $ wifi_dm "AccessPoint.*.BeaconRate?"
  Device.WiFi.AccessPoint.1.BeaconRate="Auto"
  Device.WiFi.AccessPoint.2.BeaconRate="Auto"
  Device.WiFi.AccessPoint.3.BeaconRate="Auto"
  Device.WiFi.AccessPoint.4.BeaconRate="Auto"
  Device.WiFi.AccessPoint.5.BeaconRate="Auto"
  Device.WiFi.AccessPoint.6.BeaconRate="Auto"
  Device.WiFi.AccessPoint.7.BeaconRate="Auto"
  Device.WiFi.AccessPoint.8.BeaconRate="Auto"
  Device.WiFi.AccessPoint.9.BeaconRate="Auto"

  $ wifi_dm "Radio.1.SupportedBeaconRates?"
  Device.WiFi.Radio.1.SupportedBeaconRates="10,20,55,60,90,110,120,180,240,360,480,540,ht:0,ht:1,ht:2,ht:3,ht:4,ht:5,ht:6,ht:7,ht:8,ht:9,ht:10,ht:11,ht:12,ht:13,ht:14,ht:15,ht:16,ht:17,ht:18,ht:19,ht:20,ht:21,ht:22,ht:23,ht:24,ht:25,ht:26,ht:27,ht:28,ht:29,ht:30,ht:31,he:0,he:1,he:2,he:3,he:4,he:5,he:6,he:7,he:8,he:9,he:10,he:11"

  $ wifi_dm "Radio.2.SupportedBeaconRates?"
  Device.WiFi.Radio.2.SupportedBeaconRates="60,90,120,180,240,360,480,540,ht:0,ht:1,ht:2,ht:3,ht:4,ht:5,ht:6,ht:7,ht:8,ht:9,ht:10,ht:11,ht:12,ht:13,ht:14,ht:15,ht:16,ht:17,ht:18,ht:19,ht:20,ht:21,ht:22,ht:23,ht:24,ht:25,ht:26,ht:27,ht:28,ht:29,ht:30,ht:31,vht:0,vht:1,vht:2,vht:3,vht:4,vht:5,vht:6,vht:7,vht:8,vht:9,he:0,he:1,he:2,he:3,he:4,he:5,he:6,he:7,he:8,he:9,he:10,he:11"

  $ wifi_dm "Radio.3.SupportedBeaconRates?"
  Device.WiFi.Radio.3.SupportedBeaconRates="60,90,120,180,240,360,480,540,he:0,he:1,he:2,he:3,he:4,he:5,he:6,he:7,he:8,he:9,he:10,he:11"


########################################################################
# C-2: Configure the private VAPs on 2.4 GHz (AP1), 5 GHz (AP3),       #
#   and 6 GHz (AP5). All three radios advertise the 6 Mbps legacy rate # 
########################################################################

  $ R logger -t cram "Enable private 2.4GHz vap and change beacon rate"

  $ enable_ap_sync 1 1
  AccessPoint.1.Enable=1

  $ wifi_dm 'AccessPoint.1.BeaconRate="60"'
  Device.WiFi.AccessPoint.1.BeaconRate=60

  $ wait_hapd_config "$ap1_itf" beacon_rate 60
  60

  $ wifi_dm "AccessPoint.1.BeaconRate?"
  Device.WiFi.AccessPoint.1.BeaconRate=60

  $ R logger -t cram "Enable private 5GHz vap and change beacon rate"
  $ enable_ap_sync 3 1
  AccessPoint.3.Enable=1

  $ wifi_dm 'AccessPoint.3.BeaconRate="60"'
  Device.WiFi.AccessPoint.3.BeaconRate=60

  $ wait_hapd_config "$ap3_itf" beacon_rate 60
  60

  $ wifi_dm "AccessPoint.3.BeaconRate?"
  Device.WiFi.AccessPoint.3.BeaconRate=60

  $ R logger -t cram "Enable private 6GHz vap and change beacon rate"
  $ enable_ap_sync 5 1
  AccessPoint.5.Enable=1

  $ wifi_dm 'AccessPoint.5.BeaconRate="60"'
  Device.WiFi.AccessPoint.5.BeaconRate=60

  $ wait_hapd_config "$ap5_itf" beacon_rate 60
  60

  $ wifi_dm "AccessPoint.5.BeaconRate?"
  Device.WiFi.AccessPoint.5.BeaconRate=60

########################################################################
# C-3: Reject an unsupported rate and forbidden 6 GHz modes.           #
########################################################################

  $ R logger -t cram "Set unsupported beacon rate values"

  $ R "ba-cli \"Device.WiFi.AccessPoint.1.BeaconRate='9999'\"" | grep ERROR
  ERROR.*invalid value.* (re)

  $ wait_hapd_config "$ap1_itf" beacon_rate 60
  60

  $ R "ba-cli \"Device.WiFi.AccessPoint.5.BeaconRate='ht:0'\"" | grep ERROR
  ERROR.*invalid value.* (re)

  $ wait_hapd_config "$ap5_itf" beacon_rate 60
  60

  $ R "ba-cli \"Device.WiFi.AccessPoint.5.BeaconRate='vht:0'\"" | grep ERROR
  ERROR.*invalid value.* (re)

  $ wait_hapd_config "$ap5_itf" beacon_rate 60
  60

########################################################################
# C-4: Verify independent beacon rates on the shared 5 GHz radio.      #
########################################################################

hostapd 2.12 should support independent beacon rates per BSS.
This test assumes the WNC Freedom driver also supports them.

Enable guest AP4 on the same radio as private AP3, configured in C-2:

  $ enable_ap_sync 4 1
  AccessPoint.4.Enable=1

Set AP4 to 12 Mbps (120 units of 100 kbps):

  $ wifi_dm 'AccessPoint.4.BeaconRate="120"'
  Device.WiFi.AccessPoint.4.BeaconRate=120

  $ wait_hapd_config "$ap4_itf" beacon_rate 120
  120

Read back both rates to verify that AP3 kept its 6 Mbps setting
and AP4 has its own 12 Mbps setting:

  $ wifi_dm "AccessPoint.3.BeaconRate?"
  Device.WiFi.AccessPoint.3.BeaconRate=60

  $ wait_hapd_config "$ap3_itf" beacon_rate 60
  60

  $ wifi_dm "AccessPoint.4.BeaconRate?"
  Device.WiFi.AccessPoint.4.BeaconRate=120

####################
# Restore defaults #
####################

Restore automatic beacon rates and disable the four test VAPs:

  $ R logger -t cram "Restore default BeaconRate on all vaps"

  $ wifi_dm 'AccessPoint.*.BeaconRate="Auto"'
  Device.WiFi.AccessPoint.1.BeaconRate="Auto"
  Device.WiFi.AccessPoint.2.BeaconRate="Auto"
  Device.WiFi.AccessPoint.3.BeaconRate="Auto"
  Device.WiFi.AccessPoint.4.BeaconRate="Auto"
  Device.WiFi.AccessPoint.5.BeaconRate="Auto"
  Device.WiFi.AccessPoint.6.BeaconRate="Auto"
  Device.WiFi.AccessPoint.7.BeaconRate="Auto"
  Device.WiFi.AccessPoint.8.BeaconRate="Auto"
  Device.WiFi.AccessPoint.9.BeaconRate="Auto"

  $ R logger -t cram "Disable all vaps"
  $ wifi_dm "AccessPoint.*.Enable=0"
  Device.WiFi.AccessPoint.1.Enable=0
  Device.WiFi.AccessPoint.2.Enable=0
  Device.WiFi.AccessPoint.3.Enable=0
  Device.WiFi.AccessPoint.4.Enable=0
  Device.WiFi.AccessPoint.5.Enable=0
  Device.WiFi.AccessPoint.6.Enable=0
  Device.WiFi.AccessPoint.7.Enable=0
  Device.WiFi.AccessPoint.8.Enable=0
  Device.WiFi.AccessPoint.9.Enable=0

  $ prplmesh_start

  $ R logger -t cram "$TESTFILE finished!"
