mod-whm-qca-ipq95xx handles the radios, and on a gateway it does not skip the
CAC on the DFS channel of a backhaul STA (Vendor.DfsAvailableFromSta is only
enabled on extenders):

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

  $ R logger -t cram "Starting $TESTFILE"

Every radio is handled by the vendor module:

  $ R "ba-cli -l 'WiFi.Radio.*.VendorPCISig?'" | sed '/^$/d'
  whm-qca-ipq95xx
  whm-qca-ipq95xx
  whm-qca-ipq95xx

DfsAvailableFromSta is off on every radio:

  $ R "ba-cli -j -l 'protected; WiFi.Radio.*.Vendor.DfsAvailableFromSta?'" | grep -o '"DfsAvailableFromSta":[0-9]*'
  "DfsAvailableFromSta":0
  "DfsAvailableFromSta":0
  "DfsAvailableFromSta":0
