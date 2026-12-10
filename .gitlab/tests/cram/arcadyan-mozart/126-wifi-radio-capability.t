WiFi.Radio.*.Capabilities same as DataElements Device.1.Radio.*.Capabilities

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ . "${TESTDIR}/../scripts/prplmesh_ap_mld.sh"

  $ R logger -t cram "Starting $TESTFILE"

Check Controller, Agent,FrontHaul process are Running:

  $ prplmesh_enable_mlo
  Active
  MLO_ENABLED

#########################################
#         WiFi.Radio.1                  #
#########################################

Get WiFi.Radio.1 capabilities (AP + STA), keep only *Support=, normalize and sort:

  $ wifi_out=$(R "ba-cli 'WiFi.Radio.1.Capabilities.WiFi7APRole.?' ; ba-cli 'WiFi.Radio.1.Capabilities.WiFi7STARole.?'" | grep -E 'Support=' | sed 's/.*\.\(EMLMRSupport\|EMLSRSupport\|NSTRSupport\|STRSupport\)=/\1=/' | sort)

  $ R "ba-cli 'WiFi.Radio.1.Capabilities.WiFi7APRole.?' ; ba-cli 'WiFi.Radio.1.Capabilities.WiFi7STARole.?'" | grep -E 'Support=' | sed 's/.*\.\(EMLMRSupport\|EMLSRSupport\|NSTRSupport\|STRSupport\)=/\1=/' | sort
  EMLMRSupport=0
  EMLMRSupport=0
  EMLSRSupport=1
  EMLSRSupport=1
  NSTRSupport=0
  NSTRSupport=1
  STRSupport=0
  STRSupport=1
 
Get DataElements Device.1.Radio.1 capabilities (AP + bSTA), same normalization:

  $ de_out=$(R "ba-cli 'Device.WiFi.DataElements.Network.Device.1.Radio.1.Capabilities.WiFi7APRole.?' ; ba-cli 'Device.WiFi.DataElements.Network.Device.1.Radio.1.Capabilities.WiFi7bSTARole.?'" | grep -E 'Support=' | sed 's/.*\.\(EMLMRSupport\|EMLSRSupport\|NSTRSupport\|STRSupport\)=/\1=/' | sort)

  $ R "ba-cli 'Device.WiFi.DataElements.Network.Device.1.Radio.1.Capabilities.WiFi7APRole.?' ; ba-cli 'Device.WiFi.DataElements.Network.Device.1.Radio.1.Capabilities.WiFi7bSTARole.?'" | grep -E 'Support=' | sed 's/.*\.\(EMLMRSupport\|EMLSRSupport\|NSTRSupport\|STRSupport\)=/\1=/' | sort
  EMLMRSupport=0
  EMLMRSupport=0
  EMLSRSupport=1
  EMLSRSupport=1
  NSTRSupport=0
  NSTRSupport=1
  STRSupport=0
  STRSupport=1

Compare: same values => OK, else MISMATCH and show both:

  $ [ "$wifi_out" = "$de_out" ] && echo OK || { echo MISMATCH; echo '--- WiFi.Radio.1'; echo "$wifi_out"; echo '--- DataElements'; echo "$de_out"; }
  OK

#########################################
#         WiFi.Radio.2                  #
#########################################

Get WiFi.Radio.2 capabilities (AP + STA), keep only *Support=, normalize and sort:

  $ wifi_out=$(R "ba-cli 'WiFi.Radio.2.Capabilities.WiFi7APRole.?' ; ba-cli 'WiFi.Radio.2.Capabilities.WiFi7STARole.?'" | grep -E 'Support=' | sed 's/.*\.\(EMLMRSupport\|EMLSRSupport\|NSTRSupport\|STRSupport\)=/\1=/' | sort)

Get DataElements Device.1.Radio.2 capabilities (AP + bSTA), same normalization:

  $ de_out=$(R "ba-cli 'Device.WiFi.DataElements.Network.Device.1.Radio.2.Capabilities.WiFi7APRole.?' ; ba-cli 'Device.WiFi.DataElements.Network.Device.1.Radio.2.Capabilities.WiFi7bSTARole.?'" | grep -E 'Support=' | sed 's/.*\.\(EMLMRSupport\|EMLSRSupport\|NSTRSupport\|STRSupport\)=/\1=/' | sort)

Compare: same values => OK, else MISMATCH and show both:

  $ [ "$wifi_out" = "$de_out" ] && echo OK || { echo MISMATCH; echo '--- WiFi.Radio.2'; echo "$wifi_out"; echo '--- DataElements'; echo "$de_out"; }
  OK

#########################################
#         WiFi.Radio.3                  #
#########################################

Get WiFi.Radio.3 capabilities (AP + STA), keep only *Support=, normalize and sort:

  $ wifi_out=$(R "ba-cli 'WiFi.Radio.3.Capabilities.WiFi7APRole.?' ; ba-cli 'WiFi.Radio.3.Capabilities.WiFi7STARole.?'" | grep -E 'Support=' | sed 's/.*\.\(EMLMRSupport\|EMLSRSupport\|NSTRSupport\|STRSupport\)=/\1=/' | sort)

Get DataElements Device.1.Radio.3 capabilities (AP + bSTA), same normalization:

  $ de_out=$(R "ba-cli 'Device.WiFi.DataElements.Network.Device.1.Radio.3.Capabilities.WiFi7APRole.?' ; ba-cli 'Device.WiFi.DataElements.Network.Device.1.Radio.3.Capabilities.WiFi7bSTARole.?'" | grep -E 'Support=' | sed 's/.*\.\(EMLMRSupport\|EMLSRSupport\|NSTRSupport\|STRSupport\)=/\1=/' | sort)

Compare: same values => OK, else MISMATCH and show both:

  $ [ "$wifi_out" = "$de_out" ] && echo OK || { echo MISMATCH; echo '--- WiFi.Radio.3'; echo "$wifi_out"; echo '--- DataElements'; echo "$de_out"; }
  OK

########################################
#    Verify the MaxMLDLink             #
########################################

Get WiFi device-level MLD params (normalize to Param=value, sort):

  $ R "ba-cli 'WiFi.MaxNumMLDs?' ; ba-cli 'WiFi.bSTAMLDMaxLinks?' ; ba-cli 'WiFi.APMLDMaxLinks?'" 2>&1 | grep -E 'MaxNumMLDs=|bSTAMLDMaxLinks=|APMLDMaxLinks=' | sed 's/.*\.\(MaxNumMLDs\|bSTAMLDMaxLinks\|APMLDMaxLinks\)=/\1=/' | sort
  APMLDMaxLinks=3
  MaxNumMLDs=19
  bSTAMLDMaxLinks=3

  $ wifi_mld=$(R "ba-cli -l 'Device.WiFi.MaxNumMLDs?' ; ba-cli -l 'Device.WiFi.bSTAMLDMaxLinks?' ; ba-cli -l 'Device.WiFi.APMLDMaxLinks?'" | grep -E 'MaxNumMLDs=|bSTAMLDMaxLinks=|APMLDMaxLinks=' | sed 's/.*\.\(MaxNumMLDs\|bSTAMLDMaxLinks\|APMLDMaxLinks\)=/\1=/' | sort)

Get DataElements Device.1 same params, same normalization:

  $ de_mld=$(R "ba-cli -l 'Device.WiFi.DataElements.Network.Device.1.MaxNumMLDs?' ; ba-cli -l 'Device.WiFi.DataElements.Network.Device.1.bSTAMLDMaxLinks?' ; ba-cli -l 'Device.WiFi.DataElements.Network.Device.1.APMLDMaxLinks?'" | grep -E 'MaxNumMLDs=|bSTAMLDMaxLinks=|APMLDMaxLinks=' | sed 's/.*\.\(MaxNumMLDs\|bSTAMLDMaxLinks\|APMLDMaxLinks\)=/\1=/' | sort)

  $ R "ba-cli 'Device.WiFi.DataElements.Network.Device.1.MaxNumMLDs?' ; ba-cli 'Device.WiFi.DataElements.Network.Device.1.bSTAMLDMaxLinks?' ; ba-cli 'Device.WiFi.DataElements.Network.Device.1.APMLDMaxLinks?'" | grep -E 'MaxNumMLDs=|bSTAMLDMaxLinks=|APMLDMaxLinks=' | sed 's/.*\.\(MaxNumMLDs\|bSTAMLDMaxLinks\|APMLDMaxLinks\)=/\1=/' | sort
  APMLDMaxLinks=3
  MaxNumMLDs=19
  bSTAMLDMaxLinks=3

Compare: same => OK, else MISMATCH and show both:

  $ [ "$wifi_mld" = "$de_mld" ] && echo OK || { echo MISMATCH; echo '--- WiFi'; echo "$wifi_mld"; echo '--- DataElements'; echo "$de_mld"; }
  OK

  $ prplmesh_revert_mlo_to_defaults
  Device.WiFi.AccessPoint.1.Enable="false"
  Device.WiFi.AccessPoint.2.Enable="false"
  Device.WiFi.AccessPoint.3.Enable="false"
  Device.WiFi.AccessPoint.4.Enable="false"
  Device.WiFi.AccessPoint.5.Enable="false"
  Device.WiFi.AccessPoint.6.Enable="false"
  Device.WiFi.AccessPoint.7.Enable="false"
  Device.WiFi.AccessPoint.8.Enable="false"
  Device.WiFi.AccessPoint.9.Enable="false"
  Active
  MLO_DEFAULTS_RESTORED

Final log:

  $ R logger -t cram "$TESTFILE finished!"
