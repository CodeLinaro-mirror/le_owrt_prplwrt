Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check that we've correct bridge aliases:

  $ R "ba-cli -l 'Bridging.Bridge.*.Alias?' | sed '/^$/d' | sort"
  guest
  lan
  lcm

Check that we've correct DHCP pool settings:

  $ R "ba-cli 'DHCPv4Server.Pool.?0' | grep -E '\.(Alias|MinAddress|MaxAddress|Enable|DNSServers|WINSServers|Status)=' | sed 's/^DHCPv4Server\.Pool\.[0-9]*\.//' | sort"
  Alias="guest"
  Alias="lan"
  Alias="lcm"
  DNSServers="192.168.1.1"
  DNSServers="192.168.2.1"
  DNSServers="192.168.3.1"
  Enable=1
  Enable=1
  Enable=1
  MaxAddress="192.168.1.254"
  MaxAddress="192.168.2.249"
  MaxAddress="192.168.3.249"
  MinAddress="192.168.1.2"
  MinAddress="192.168.2.100"
  MinAddress="192.168.3.100"
  Status="Enabled"
  Status="Enabled"
  Status="Enabled"
  WINSServers=""
  WINSServers=""
  WINSServers=""

  $ R "ba-cli 'DHCPv6Server.Pool.?0' | grep -E '\.(Alias|Enable|IANAEnable|IAPDEnable)=' | sed 's/^DHCPv6Server\.Pool\.[0-9]*\.//' | sort"
  Alias="guest"
  Alias="lan"
  Alias="lcm"
  Enable=1
  Enable=1
  Enable=1
  IANAEnable=1
  IANAEnable=1
  IANAEnable=1
  IAPDEnable=0
  IAPDEnable=0
  IAPDEnable=0

Check the status of the DHCPv6 pools on the wired bridges by name. The guest
pool needs working Wi-Fi and is checked in ubus-dhcpv6-guest-pool.t:

  $ R "ba-cli -j -l 'DHCPv6Server.Pool.?0'" | jq -r '.[0][] | select(has("Alias") and .Alias != "guest") | "\(.Alias) \(.Status)"' | sort
  lan Enabled
  lcm Enabled

Check that aclmanager has expected setup:

  $ R "ba-cli -j -l 'ACLManager.Role.?0' | jsonfilter -e '@[0][*].Name' -e '@[0][*].Alias' | sort"
  admin
  cpe-Role-1
  cpe-Role-2
  cpe-Role-3
  cpe-Role-4
  cpe-Role-5
  cwmp
  cwmpd
  operator
  untrusted

Check that Users.Role component has expected setup:

  $ R "ba-cli -j -l 'Users.Role.?0' | jsonfilter -e '@[0][*].Alias' -e '@[0][*].RoleName' | sort"
  acl
  acl-role
  admin
  admin-role
  bus-access
  bus-access-role
  guest
  guest-role
  untrusted
  untrusted-role

Check that we've correct hostname and release info:

  $ R "ba-cli -j -l 'system.board()' | grep '^\[' | jsonfilter -e '@[0].hostname' -e '@[0].release.distribution'"
  prplOS.lan
  prplOS
