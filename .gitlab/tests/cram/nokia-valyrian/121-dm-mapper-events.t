Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ alias C="${CRAM_REMOTE_COPY:-}"
  $ C ${TESTDIR}/../scripts/target/usp-events.lua root@${TARGET_LAN_IP}:/tmp/usp-event.lua 2>/dev/null

  $ R logger -t cram "Starting $TESTFILE"

Register some data Change event from USP:

  $ R "ba-cli WiFi.AccessPoint.1.Enable=0" > /dev/null 2>&1

  $ sleep 1

  $ R "lua /tmp/usp-event.lua 'Device.WiFi.AccessPoint.1.Enable!' 'dm:object-changed' \"contains('parameters.Enable')\"  broker > /tmp/usp_events &"
  $ R "lua /tmp/usp-event.lua 'Device.WiFi.AccessPoint.1.Enable!' 'dm:object-changed' \"contains('parameters.Enable')\" > /tmp/pwhm_usp_events &"

  $ sleep 1

  $ R "ba-cli WiFi.AccessPoint.1.Enable=1" > /dev/null 2>&1

  $ sleep 20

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

Register some data Change event on the native path with ba-cli:

  $ R "( (echo '!amx variable raw-event = true'; echo 'WiFi.AccessPoint.1.?&'; sleep 6; echo '!amx exit') | ba-cli -l -j 2>/dev/null | grep '^{' > /tmp/ba_cli_events ) &"
  $ R "lua /tmp/usp-event.lua 'Device.WiFi.AccessPoint.1.Enable!' 'dm:object-changed' \"contains('parameters.Enable')\" > /tmp/pwhm_usp_events &"

  $ sleep 1

  $ R "ba-cli Device.WiFi.AccessPoint.1.Enable=1" > /dev/null 2>&1

  $ sleep 8

  $ R "cat /tmp/ba_cli_events" | jq -cS 'select(.notification == "dm:object-changed" and .parameters.Enable != null) | {eobject, notification, object, parameters, path}'
  {"eobject":"WiFi.AccessPoint.[DEFAULT_RADIO0].","notification":"dm:object-changed","object":"WiFi.AccessPoint.DEFAULT_RADIO0.","parameters":{"Enable":{"from":0,"to":1}},"path":"WiFi.AccessPoint.1."}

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

  $ R "usp-cli WiFi.AccessPoint.1.Enable=0" > /dev/null 2>&1

  $ R logger -t cram "$TESTFILE finished!"

