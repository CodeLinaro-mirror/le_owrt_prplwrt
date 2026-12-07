Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Skip when the firmware has no cellular support:
  $ [ "${DUT_HAS_MODEM:-1}" = "1" ] || exit 80

Check that ubus has expected Cellular datamodels available:

  $ R "(for o in Cellular SessionManagement TrustedElements; do ba-cli -l \"protected; ls -r \$o.\" </dev/null; done; ba-cli -l 'protected; ls Device.' </dev/null) | sed '/^$/d; s/\.$//' | grep -e '^Cellular' -e '^Device.Cellular$' -e '^Device.SessionManagement$' -e '^Device.TrustedElements$' -e '^SessionManagement' -e '^TrustedElements' | grep -v -e '\.[[:digit:]]' | sort"
  Cellular
  Cellular.AccessPoint
  Cellular.Interface
  Device.Cellular
  Device.SessionManagement
  Device.TrustedElements
  SessionManagement
  SessionManagement.PDN
  SessionManagement.PDP
  SessionManagement.PDU
  SessionManagement.Session
  TrustedElements
  TrustedElements.SIM
