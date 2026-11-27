prplMesh DPP checks on a single device: the DUT runs the Controller and the Agent.
There is no second device, so this does not run a DPP onboarding over the air. It checks:
- the Controller ProvisionedDPP table (add, read back, invalid values, remove);
- the pWHM DPP data model (WiFi.DPPRelay, AccessPoint DPP Role);
- that Agent Configuration.EnableDPPOnboarding starts and stops the DPP relay
  (WiFi.DPPRelay and the hostapd dpp_controller of the fronthaul VAPs) at runtime,
  without an Agent reset.

Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ . "${TESTDIR}/../scripts/wifi.sh"

  $ R logger -t cram "Starting $TESTFILE"

  $ check_wifi_defaults
  $ testbed_set_wifi_defaults

Poll a parameter until it has the expected value (max 30s). On timeout it prints the
parameter, so a timeout inside a loop also fails the test:

  $ wait_dm_value() { local i; for i in $(seq 30); do [ "$(R "ba-cli -l '$1?'" | sed '/^$/d')" = "$2" ] && return 0; sleep 1; done; echo "timeout: $1 != $2"; return 1; }

If the test is interrupted (e.g. CI timeout), remove the test DPP URI, enable DPP onboarding again
and restore the default AccessPoint configuration:

  $ cleanup_dpp() { R "ba-cli -l 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[Alias==\"cram\"].-'"; R "ba-cli -l X_PRPLWARE-COM_Agent.Configuration.EnableDPPOnboarding=1"; prplmesh_stop; disable_ap 1; disable_ap 3; disable_ap 5; R "ba-cli -l WiFi.AccessPoint.*.DPP.Enable=0"; set_default_ap_mldunit; sleep 10; prplmesh_start; } > /dev/null 2>&1
  $ trap cleanup_dpp EXIT
  $ trap 'exit 129' HUP
  $ trap 'exit 130' INT
  $ trap 'exit 143' TERM

Check the Controller ProvisionedDPP table:

  $ R logger -t cram "First subtest : Controller ProvisionedDPP"

  $ R "ba-cli -l 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.*.-'" > /dev/null 2>&1 || true

  $ R "ba-cli -l X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPPNumberOfEntries?" | sed '/^$/d'
  0

Add a DPP URI and read it back:

  $ URI="DPP:C:81/1,115/36;K:MDkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDIgADURzxmttZoIRIPWGoQMV00XHWCAQIhXruVWOz0NjlkIA=;;"

  $ R "ba-cli -l 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.+{Alias=\"cram\", DPPURI=\"$URI\"}'" > /dev/null 2>&1

  $ R "ba-cli -l X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPPNumberOfEntries?" | sed '/^$/d'
  1

  $ R "ba-cli -l 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[Alias==\"cram\"].DPPURI?'" | grep -cxF "$URI"
  1

The entry is also visible over USP:

  $ wifi_dm "DataElements.Network.ProvisionedDPPNumberOfEntries?"
  Device.WiFi.DataElements.Network.ProvisionedDPPNumberOfEntries=1

These entries are refused: an Alias that does not start with a letter, an Alias that
already exists, and a DPPURI longer than 2048 characters:

  $ R "ba-cli -l 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.+{Alias=\"1cram\", DPPURI=\"$URI\"}'" > /dev/null 2>&1 || true

  $ R "ba-cli -l 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.+{Alias=\"cram\", DPPURI=\"$URI\"}'" > /dev/null 2>&1 || true

  $ LONG_URI="DPP:K:$(head -c 2100 /dev/zero | tr '\0' 'A');;"
  $ R "ba-cli -l 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.+{Alias=\"cramlong\", DPPURI=\"$LONG_URI\"}'" > /dev/null 2>&1 || true

  $ R "ba-cli -l X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPPNumberOfEntries?" | sed '/^$/d'
  1

Clearing DPPURI withdraws the URI but keeps the entry:

  $ R "ba-cli -l 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[Alias==\"cram\"].DPPURI=\"\"'" > /dev/null 2>&1

  $ R "ba-cli -l 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[Alias==\"cram\"].DPPURI?'" | sed '/^$/d'

  $ R "ba-cli -l X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPPNumberOfEntries?" | sed '/^$/d'
  1

Remove the entry:

  $ R "ba-cli -l 'X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPP.[Alias==\"cram\"].-'" > /dev/null 2>&1

  $ R "ba-cli -l X_PRPLWARE-COM_WiFiController.Network.ProvisionedDPPNumberOfEntries?" | sed '/^$/d'
  0

Check the pWHM DPP data model:

  $ R logger -t cram "Second subtest : pWHM DPP data model"

  $ wifi_dm "DPPRelay.LocalTCPPort?" "WiFi." "ba-cli"
  WiFi.DPPRelay.LocalTCPPort=8908

The AccessPoint DPP Role only accepts Configurator or Relay:

  $ R "ba-cli -l 'WiFi.AccessPoint.3.DPP.Role=\"Enrollee\"'" > /dev/null 2>&1 || true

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

Print the dpp_controller lines of the 5GHz hostapd configuration, after polling for the expected number of lines (max 30s):

  $ hapd_dpp_controller() { local i; for i in $(seq 30); do [ "$(R "grep -c '^dpp_controller=' /tmp/${itf%.*}_hapd.conf")" = "$1" ] && break; sleep 1; done; R "grep '^dpp_controller=' /tmp/${itf%.*}_hapd.conf || echo 'no dpp_controller'"; }

With DPP onboarding enabled, the relay listens on 127.0.0.1:8908 (0100007F:22CC in /proc/net/tcp),
the fronthaul VAPs have DPP enabled with Role Relay, and the backhaul VAPs do not:

  $ wait_dm_value WiFi.DPPRelay.RelayEnable 1
  $ wifi_dm "DPPRelay.RelayEnable?" "WiFi." "ba-cli"
  WiFi.DPPRelay.RelayEnable=1

  $ R "grep -c ' 0100007F:22CC 00000000:0000 0A ' /proc/net/tcp || true"
  1

  $ for ap in 1 3 5; do wait_dm_value WiFi.AccessPoint.$ap.DPP.Enable 1; done

  $ for ap in 1 3 5; do wifi_dm "AccessPoint.$ap.DPP.Enable?" "WiFi." "ba-cli"; wifi_dm "AccessPoint.$ap.DPP.Role?" "WiFi." "ba-cli"; done
  WiFi.AccessPoint.1.DPP.Enable=1
  WiFi.AccessPoint.1.DPP.Role="Relay"
  WiFi.AccessPoint.3.DPP.Enable=1
  WiFi.AccessPoint.3.DPP.Role="Relay"
  WiFi.AccessPoint.5.DPP.Enable=1
  WiFi.AccessPoint.5.DPP.Role="Relay"

  $ for ap in 7 8 9; do wifi_dm "AccessPoint.$ap.DPP.Enable?" "WiFi." "ba-cli"; done
  WiFi.AccessPoint.7.DPP.Enable=0
  WiFi.AccessPoint.8.DPP.Enable=0
  WiFi.AccessPoint.9.DPP.Enable=0

  $ hapd_dpp_controller 1
  dpp_controller=ipaddr=127.0.0.1 pkhash=0000000000000000000000000000000000000000000000000000000000000000

Disable DPP onboarding: the relay stops and the fronthaul VAPs disable DPP, without an Agent reset:

  $ R "ba-cli -l X_PRPLWARE-COM_Agent.Configuration.EnableDPPOnboarding=0" | sed '/^$/d'
  0

  $ wait_dm_value WiFi.DPPRelay.RelayEnable 0
  $ wifi_dm "DPPRelay.RelayEnable?" "WiFi." "ba-cli"
  WiFi.DPPRelay.RelayEnable=0

  $ R "grep -c ' 0100007F:22CC 00000000:0000 0A ' /proc/net/tcp || true"
  0

  $ for ap in 1 3 5; do wait_dm_value WiFi.AccessPoint.$ap.DPP.Enable 0; done

  $ for ap in 1 3 5; do wifi_dm "AccessPoint.$ap.DPP.Enable?" "WiFi." "ba-cli"; done
  WiFi.AccessPoint.1.DPP.Enable=0
  WiFi.AccessPoint.3.DPP.Enable=0
  WiFi.AccessPoint.5.DPP.Enable=0

  $ hapd_dpp_controller 0
  no dpp_controller

  $ prplmesh_agent_poll_operational 5
  Agent Operational

Enable DPP onboarding again: the relay and the fronthaul DPP configuration come back:

  $ R "ba-cli -l X_PRPLWARE-COM_Agent.Configuration.EnableDPPOnboarding=1" | sed '/^$/d'
  1

  $ wait_dm_value WiFi.DPPRelay.RelayEnable 1
  $ wifi_dm "DPPRelay.RelayEnable?" "WiFi." "ba-cli"
  WiFi.DPPRelay.RelayEnable=1

  $ R "grep -c ' 0100007F:22CC 00000000:0000 0A ' /proc/net/tcp || true"
  1

  $ for ap in 1 3 5; do wait_dm_value WiFi.AccessPoint.$ap.DPP.Enable 1; done

  $ for ap in 1 3 5; do wifi_dm "AccessPoint.$ap.DPP.Enable?" "WiFi." "ba-cli"; wifi_dm "AccessPoint.$ap.DPP.Role?" "WiFi." "ba-cli"; done
  WiFi.AccessPoint.1.DPP.Enable=1
  WiFi.AccessPoint.1.DPP.Role="Relay"
  WiFi.AccessPoint.3.DPP.Enable=1
  WiFi.AccessPoint.3.DPP.Role="Relay"
  WiFi.AccessPoint.5.DPP.Enable=1
  WiFi.AccessPoint.5.DPP.Role="Relay"

  $ hapd_dpp_controller 1
  dpp_controller=ipaddr=127.0.0.1 pkhash=0000000000000000000000000000000000000000000000000000000000000000

  $ prplmesh_agent_poll_operational 5
  Agent Operational

Restore the default configuration:

  $ R logger -t cram "Restore default configuration"

  $ prplmesh_stop
  $ R "sed -i 's/use_dataelements_vap_configs=./use_dataelements_vap_configs=0/g' /opt/prplmesh/config/beerocks_controller.conf"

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

  $ trap - EXIT HUP INT TERM

  $ R logger -t cram "$TESTFILE finished!"
