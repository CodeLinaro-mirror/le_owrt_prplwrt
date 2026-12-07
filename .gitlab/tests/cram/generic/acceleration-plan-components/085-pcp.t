Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check PCP root datamodel:

  $ R "ba-cli -j -l 'protected; PCP.?0' | grep '^\[{'" | jq -cS '.'
  [{"PCP.":{"ClientNumberOfEntries":1,"Debug":0,"Enable":0,"OptionList":"1,3","PreferredVersion":2,"SupportedVersions":"0,1,2"}}]

Add Client:

  $ R "ba-cli PCP.Client+{WANInterface = \"Device.Logical.Interface.1.\"}" > /dev/null; sleep 2

Check Client parameters:

  $ R "ba-cli -j -l 'PCP.Client.2.?0' | jsonfilter -e '@[0][*].WANInterface' -e '@[0][*].Status' | sort"
  Device.Logical.Interface.1.
  StackDisabled

Add Server:

  $ R "ba-cli PCP.Client.2.Server+{Origin = \"DHCPv6\"}" > /dev/null; sleep 2

Check Server parameters:

  $ R "ba-cli -j -l 'PCP.Client.2.Server.1.?0' | jsonfilter -e '@[0][*].Status' -e '@[0][*].Origin' | sort"
  DHCPv6
  Disabled
