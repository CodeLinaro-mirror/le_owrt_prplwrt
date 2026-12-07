Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check that we've expected datamodel:

  $ R "ba-cli -l 'ls -r UserInterface.' | sed 's/\.$//' | grep UserInterface. | grep -vE '^UserInterface\.HTTPAccess\.[0-9]+\.Session\.[0-9]+$' | sort"
  UserInterface.HTTPAccess
  UserInterface.HTTPAccess.1
  UserInterface.HTTPAccess.1.Session
  UserInterface.HTTPAccess.1.X_PRPLWARE-COM_HTTPConfig
  UserInterface.HTTPAccess.2
  UserInterface.HTTPAccess.2.Session
  UserInterface.HTTPAccess.2.X_PRPLWARE-COM_HTTPConfig

  $ R "ba-cli -j -l 'UserInterface.HTTPAccess.?0' | jsonfilter -e '@[0][*].Port' -e '@[0][*].Status' -e '@[0][*].AccessType' -e '@[0][*].Alias' | sort"
  80
  8090
  Down
  LocalAccess
  LocalGUI
  RemoteAccess
  RemoteGUI
  Up

Check that prpl-webui is available from LAN by default:

  $ curl --silent --max-time 3 "http://${TARGET_LAN_IP}" | grep -c prpl-webui/config/environment
  1

Disable prpl-webui access from LAN:

  $ R "ba-cli -j -l 'UserInterface.HTTPAccess.1.Enable=false'" | sed '/^$/d' ; sleep 2
  [{"UserInterface.HTTPAccess.1.":{"Enable":0}}]
Check that prpl-webui is not available from LAN:

  $ curl --silent --max-time 1 "http://${TARGET_LAN_IP}" | grep -c prpl-webui/config/environment
  0
  [1]

Enable prpl-webui access from LAN:

  $ R "ba-cli -j -l 'UserInterface.HTTPAccess.1.Enable=true'" | sed '/^$/d'
  [{"UserInterface.HTTPAccess.1.":{"Enable":1}}]

Check that prpl-webui is available from LAN again:

  $ curl --silent --retry-connrefused --retry 3 --max-time 3 "http://${TARGET_LAN_IP}" | grep -c prpl-webui/config/environment
  1
