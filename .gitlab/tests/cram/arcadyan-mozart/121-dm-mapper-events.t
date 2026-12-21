Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ alias C="${CRAM_REMOTE_COPY:-}"
  $ . "${TESTDIR}/../scripts/wifi.sh"
  $ C ${TESTDIR}/../scripts/target/usp-events.lua root@${TARGET_LAN_IP}:/tmp/usp-event.lua 2>/dev/null
  $ C ${TESTDIR}/../scripts/target/ubus-events.lua root@${TARGET_LAN_IP}:/tmp/ubus-event.lua 2>/dev/null

  $ R logger -t cram "Starting $TESTFILE"

This test only needs pWHM and the data model mapper. With the prplMesh Controller running, every
AccessPoint.Enable change starts an AP-Autoconfiguration round that can overwrite the next change
(PPM-4116), so switch prplMesh to Not-Multi-AP mode for the duration of the test:

  $ R ba-cli -l X_PRPLWARE-COM_ProcessManager.PrplMesh.ManagementMode="Not-Multi-AP" | tr -d '\n'
  Not-Multi-AP (no-eol)

  $ i=0; while [ $i -lt 20 ]; do R "ba-cli -l X_PRPLWARE-COM_ProcessManager.PrplMesh.Status?" | grep -q Active && break; i=$((i+1)); sleep 1; done
  $ R ba-cli -l X_PRPLWARE-COM_ProcessManager.PrplMesh.Status? | tr -d '\n'
  Active (no-eol)

The mode change makes the data model mapper register its USP paths again a few seconds later.
A subscription made before that is finished is rejected, so wait for it:

  $ sleep 10

Register some data Change event from USP:

  $ R "ba-cli WiFi.AccessPoint.1.Enable=0" > /dev/null 2>&1

  $ sleep 1

  $ R "lua /tmp/usp-event.lua 'Device.WiFi.AccessPoint.1.Enable!' 'dm:object-changed' \"contains('parameters.Enable')\"  broker > /tmp/usp_events &"
  $ R "lua /tmp/usp-event.lua 'Device.WiFi.AccessPoint.1.Enable!' 'dm:object-changed' \"contains('parameters.Enable')\" > /tmp/pwhm_usp_events &"

  $ sleep 1

  $ R "ba-cli WiFi.AccessPoint.1.Enable=1" > /dev/null 2>&1

  $ sleep 5

  $ R "cat /tmp/usp_events"
  Event dm:object-changed
  {
      object = "Device.WiFi.AccessPoint.1.",
      parameters = {
          Enable = {
              from = "",
              to = "true"
          }
      },
      path = "Device.WiFi.AccessPoint.1."
  }

  $ R "cat /tmp/pwhm_usp_events"
  Event dm:object-changed
  {
      object = "Device.WiFi.AccessPoint.1.",
      parameters = {
          Enable = {
              from = "",
              to = "true"
          }
      },
      path = "Device.WiFi.AccessPoint.1."
  }

  $ R "ba-cli WiFi.AccessPoint.1.Enable=0" > /dev/null 2>&1

  $ sleep 1

Register some data Change event from UBUS:

  $ R "lua /tmp/ubus-event.lua 'WiFi.AccessPoint.1.Enable!' 'dm:object-changed' \"contains('parameters.Enable')\" > /tmp/ubus_events &"
  $ R "lua /tmp/usp-event.lua 'Device.WiFi.AccessPoint.1.Enable!' 'dm:object-changed' \"contains('parameters.Enable')\" > /tmp/pwhm_usp_events &"

  $ sleep 1

  $ R "ba-cli Device.WiFi.AccessPoint.1.Enable=1" > /dev/null 2>&1

  $ sleep 5

  $ R "cat /tmp/ubus_events"
  Event dm:object-changed
  {
      eobject = "WiFi.AccessPoint.[DEFAULT_RADIO0].",
      object = "WiFi.AccessPoint.DEFAULT_RADIO0.",
      parameters = {
          Enable = {
              from = 0,
              to = 1
          }
      },
      path = "WiFi.AccessPoint.1."
  }

  $ R "cat /tmp/pwhm_usp_events"
  Event dm:object-changed
  {
      object = "Device.WiFi.AccessPoint.1.",
      parameters = {
          Enable = {
              from = "",
              to = "true"
          }
      },
      path = "Device.WiFi.AccessPoint.1."
  }

  $ enable_ap_sync 1 0
  AccessPoint.\d+.Enable=0 (re)

Restore Controller+Agent mode and wait for the Agent:

  $ R ba-cli -l X_PRPLWARE-COM_ProcessManager.PrplMesh.ManagementMode="Multi-AP-Controller-and-Agent" | tr -d '\n'
  Multi-AP-Controller-and-Agent (no-eol)

  $ i=0; while [ $i -lt 120 ]; do R "ba-cli -l X_PRPLWARE-COM_Agent.Info.CurrentState?" | grep -q OPERATIONAL && break; i=$((i+2)); sleep 2; done
  $ R "ba-cli -l X_PRPLWARE-COM_Agent.Info.CurrentState?" | grep -c OPERATIONAL
  1

  $ R ba-cli -l X_PRPLWARE-COM_ProcessManager.PrplMesh.Status? | tr -d '\n'
  Active (no-eol)

  $ R logger -t cram "$TESTFILE finished!"

