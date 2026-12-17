prplMesh DPP checks on a single device: the DUT runs the Controller and the Agent.
There is no second device, so this does not run a DPP onboarding over the air. It checks:
- the Controller ProvisionedDPP table (add, read back, refused values, remove);
- the pWHM DPP data model (WiFi.DPPRelay, AccessPoint DPP Role);
- that Agent Configuration.EnableDPPOnboarding starts and stops the DPP relay
(WiFi.DPPRelay and the hostapd dpp_controller of the fronthaul VAPs) at runtime,
without an Agent reset.

Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ . "${TESTDIR}/../scripts/prplmesh_dpp.sh"

  $ R logger -t cram "Starting $TESTFILE"

  $ disable_all_aps
  $ check_wifi_defaults
  $ testbed_set_wifi_defaults

Check the Controller ProvisionedDPP table:

  $ R logger -t cram "First subtest : Controller ProvisionedDPP"

  $ R "ba-cli -l X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPPNumberOfEntries?" | sed '/^$/d'
  0

Add a DPP URI and read it back:

  $ URI="DPP:C:81/1,115/36;K:MDkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDIgADURzxmttZoIRIPWGoQMV00XHWCAQIhXruVWOz0NjlkIA=;;"

  $ R "ba-cli 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.+{Alias=\"cram\", DPPURI=\"$URI\"}'" | grep -Ev '^(>|$)'
  X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[0-9]+. (re)
  X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[0-9]+.Alias="cram" (re)

  $ R "ba-cli -l X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPPNumberOfEntries?" | sed '/^$/d'
  1

  $ R "ba-cli -l 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[Alias==\"cram\"].DPPURI?'" | sed '/^$/d'
  DPP:C:81/1,115/36;K:MDkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDIgADURzxmttZoIRIPWGoQMV00XHWCAQIhXruVWOz0NjlkIA=;;

The entry is also visible over USP:

  $ wifi_dm "DataElements.Network.ProvisionedDPPNumberOfEntries?"
  Device.WiFi.DataElements.Network.ProvisionedDPPNumberOfEntries=1

These entries are refused: an Alias that does not start with a letter, an Alias that
already exists, and a DPPURI longer than 2048 characters:

  $ R "ba-cli 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.+{Alias=\"1cram\", DPPURI=\"$URI\"}' 2>&1" | grep -Ev '^(>|$|\+)'
  ERROR: add X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP. failed \([0-9]+ - .*\) (re)

  $ R "ba-cli 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.+{Alias=\"cram\", DPPURI=\"$URI\"}' 2>&1" | grep -Ev '^(>|$|\+)'
  ERROR: add X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP. failed \([0-9]+ - .*\) (re)

  $ LONG_URI="DPP:K:$(head -c 2100 /dev/zero | tr '\0' 'A');;"
  $ R "ba-cli 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.+{Alias=\"cramlong\", DPPURI=\"$LONG_URI\"}' 2>&1" | grep -Ev '^(>|$|\+)'
  ERROR: add X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP. failed \([0-9]+ - .*\) (re)

  $ R "ba-cli -l X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPPNumberOfEntries?" | sed '/^$/d'
  1

Clearing DPPURI withdraws the URI but keeps the entry:

  $ R "ba-cli 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[Alias==\"cram\"].DPPURI=\"\"'" | grep '^X_.*DPPURI='
  X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[0-9]+.DPPURI="" (re)

  $ R "ba-cli -l X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPPNumberOfEntries?" | sed '/^$/d'
  1

Remove the entry:

  $ R "ba-cli 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[Alias==\"cram\"].-'" | grep -Ev '^(>|$)'
  X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[0-9]+. (re)

  $ R "ba-cli -l X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPPNumberOfEntries?" | sed '/^$/d'
  0

Check the pWHM DPP data model:

  $ R logger -t cram "Second subtest : pWHM DPP data model"

  $ wifi_dm "DPPRelay.LocalTCPPort?" "WiFi." "ba-cli"
  WiFi.DPPRelay.LocalTCPPort=8908

The AccessPoint DPP Role only accepts Relay (`SupportedRoles="Relay"`):

  $ R "ba-cli 'WiFi.AccessPoint.3.DPP.Role=\"Enrollee\"' 2>&1" | grep -Ev '^(>|$|\+)'
  ERROR: set WiFi.AccessPoint.3.DPP.Role failed \([0-9]+ - .*\) (re)

  $ wifi_dm "AccessPoint.3.DPP.Role?" "WiFi." "ba-cli"
  WiFi.AccessPoint.3.DPP.Role="Relay"

DPP onboarding is enabled by default on the Agent:

  $ R "ba-cli -l X_PRPLWARE-COM_Agent.Configuration.EnableDPPOnboarding?" | sed '/^$/d'
  1

Check that the Agent DPP relay follows EnableDPPOnboarding:

  $ R logger -t cram "Third subtest : Agent DPP relay"

Enable the private VAPs, so prplMesh configures them as fronthaul BSSs:

  $ prplmesh_stop
  $ R "sed -i 's/use_dataelements_vap_configs=./use_dataelements_vap_configs=0/g' /opt/prplmesh/config/beerocks_controller.conf"
  $ R "grep '^use_dataelements_vap_configs=' /opt/prplmesh/config/beerocks_controller.conf"
  use_dataelements_vap_configs=0

  $ enable_ap 1
  Device.WiFi.AccessPoint.1 enabled

  $ enable_ap 3
  Device.WiFi.AccessPoint.3 enabled

  $ enable_ap 5
  Device.WiFi.AccessPoint.5 enabled

  $ prplmesh_start

  $ prplmesh_agent_poll_operational 30
  Agent Operational

The 5GHz private VAP is used to check the hostapd configuration:

  $ itf=$(R "usp-cli -l Device.WiFi.AccessPoint.3.SSIDReference+.Name?" | sed '/^$/d')

With DPP onboarding enabled, the relay listens on 127.0.0.1:8908 (0100007F:22CC in /proc/net/tcp),
the fronthaul VAPs have DPP enabled with Role Relay, and the backhaul VAPs do not:

  $ dm_wait_for_value WiFi.DPPRelay.Enable 1 30
  WiFi.DPPRelay.Enable matched /1/ after [0-9]+s (re)

  $ R "grep -c ' 0100007F:22CC 00000000:0000 0A ' /proc/net/tcp || true"
  1

  $ for ap in 1 3 5; do dm_wait_for_value WiFi.AccessPoint.$ap.DPP.Enable 1 30; done
  WiFi.AccessPoint.1.DPP.Enable matched /1/ after [0-9]+s (re)
  WiFi.AccessPoint.3.DPP.Enable matched /1/ after [0-9]+s (re)
  WiFi.AccessPoint.5.DPP.Enable matched /1/ after [0-9]+s (re)

  $ for ap in 1 3 5; do wifi_dm "AccessPoint.$ap.DPP.Role?" "WiFi." "ba-cli"; done
  WiFi.AccessPoint.1.DPP.Role="Relay"
  WiFi.AccessPoint.3.DPP.Role="Relay"
  WiFi.AccessPoint.5.DPP.Role="Relay"

  $ for ap in 7 8 9; do wifi_dm "AccessPoint.$ap.DPP.Enable?" "WiFi." "ba-cli"; done
  WiFi.AccessPoint.7.DPP.Enable=0
  WiFi.AccessPoint.8.DPP.Enable=0
  WiFi.AccessPoint.9.DPP.Enable=0

  $ wait_hapd_conf_lines "$itf" '^dpp_controller=' 1
  dpp_controller=ipaddr=127.0.0.1 pkhash=0000000000000000000000000000000000000000000000000000000000000000

Disable DPP onboarding: the relay stops and the fronthaul VAPs disable DPP, without an Agent reset:

  $ R "ba-cli -l X_PRPLWARE-COM_Agent.Configuration.EnableDPPOnboarding=0" | sed '/^$/d'
  0

  $ dm_wait_for_value WiFi.DPPRelay.Enable 0 30
  WiFi.DPPRelay.Enable matched /0/ after [0-9]+s (re)

  $ R "grep -c ' 0100007F:22CC 00000000:0000 0A ' /proc/net/tcp || true"
  0

  $ for ap in 1 3 5; do dm_wait_for_value WiFi.AccessPoint.$ap.DPP.Enable 0 30; done
  WiFi.AccessPoint.1.DPP.Enable matched /0/ after [0-9]+s (re)
  WiFi.AccessPoint.3.DPP.Enable matched /0/ after [0-9]+s (re)
  WiFi.AccessPoint.5.DPP.Enable matched /0/ after [0-9]+s (re)

  $ wait_hapd_conf_lines "$itf" '^dpp_controller=' 0
  no match

  $ prplmesh_agent_poll_operational 5
  Agent Operational

Enable DPP onboarding again: the relay and the fronthaul DPP configuration come back:

  $ R "ba-cli -l X_PRPLWARE-COM_Agent.Configuration.EnableDPPOnboarding=1" | sed '/^$/d'
  1

  $ dm_wait_for_value WiFi.DPPRelay.Enable 1 30
  WiFi.DPPRelay.Enable matched /1/ after [0-9]+s (re)

  $ R "grep -c ' 0100007F:22CC 00000000:0000 0A ' /proc/net/tcp || true"
  1

  $ for ap in 1 3 5; do dm_wait_for_value WiFi.AccessPoint.$ap.DPP.Enable 1 30; done
  WiFi.AccessPoint.1.DPP.Enable matched /1/ after [0-9]+s (re)
  WiFi.AccessPoint.3.DPP.Enable matched /1/ after [0-9]+s (re)
  WiFi.AccessPoint.5.DPP.Enable matched /1/ after [0-9]+s (re)

  $ for ap in 1 3 5; do wifi_dm "AccessPoint.$ap.DPP.Role?" "WiFi." "ba-cli"; done
  WiFi.AccessPoint.1.DPP.Role="Relay"
  WiFi.AccessPoint.3.DPP.Role="Relay"
  WiFi.AccessPoint.5.DPP.Role="Relay"

  $ wait_hapd_conf_lines "$itf" '^dpp_controller=' 1
  dpp_controller=ipaddr=127.0.0.1 pkhash=0000000000000000000000000000000000000000000000000000000000000000

  $ prplmesh_agent_poll_operational 5
  Agent Operational

Restore the default configuration:

  $ R logger -t cram "Restore default configuration"

  $ prplmesh_stop

  $ disable_ap 1
  Device.WiFi.AccessPoint.1 disabled

  $ disable_ap 3
  Device.WiFi.AccessPoint.3 disabled

  $ disable_ap 5
  Device.WiFi.AccessPoint.5 disabled

DPP Enable is persistent in pWHM, so set it back to its default:

  $ R "ba-cli -l WiFi.AccessPoint.*.DPP.Enable=0" | sed '/^$/d' | sort -u
  0

  $ set_default_ap_mldunit
  $ sleep 10

  $ prplmesh_start

Check that the test left no DPP configuration behind:

  $ R "ba-cli -l X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPPNumberOfEntries?" | sed '/^$/d'
  0

  $ R "ba-cli -l X_PRPLWARE-COM_Agent.Configuration.EnableDPPOnboarding?" | sed '/^$/d'
  1

  $ R logger -t cram "$TESTFILE finished!"
