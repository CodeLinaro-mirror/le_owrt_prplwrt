Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check that we've correct bridge aliases:

  $ R "ubus call Bridging _get \"{'rel_path':'Bridge.*.Alias'}\" | jsonfilter -e @[*].Alias | sort"
  guest
  lan
  lcm

Check that we've correct DHCP pool settings:

  $ R "ubus call DHCPv4Server.Pool _get \"{'rel_path':''}\" | grep -E '(Alias|MinAddres|MaxAddress|Enable|Servers|Status)' | sort"
  \t\t"Alias": "guest", (esc)
  \t\t"Alias": "lan", (esc)
  \t\t"Alias": "lcm", (esc)
  \t\t"DNSServers": "192.168.1.1", (esc)
  \t\t"DNSServers": "192.168.2.1", (esc)
  \t\t"DNSServers": "192.168.3.1", (esc)
  \t\t"Enable": true, (esc)
  \t\t"Enable": true, (esc)
  \t\t"Enable": true, (esc)
  \t\t"MaxAddress": "192.168.1.254", (esc)
  \t\t"MaxAddress": "192.168.2.249", (esc)
  \t\t"MaxAddress": "192.168.3.249", (esc)
  \t\t"MinAddress": "192.168.1.2", (esc)
  \t\t"MinAddress": "192.168.2.100", (esc)
  \t\t"MinAddress": "192.168.3.100", (esc)
  \t\t"Status": "Enabled", (esc)
  \t\t"Status": "Enabled", (esc)
  \t\t"Status": "Enabled", (esc)
  \t\t"WINSServers": "", (esc)
  \t\t"WINSServers": "", (esc)
  \t\t"WINSServers": "", (esc)

  $ R "ubus call DHCPv6Server.Pool _get \"{'rel_path':''}\" | grep -E '\"(Alias|Enable|IANAEnable|IAPDEnable)\":' | sort"
  \t\t"Alias": "guest", (esc)
  \t\t"Alias": "lan", (esc)
  \t\t"Alias": "lcm", (esc)
  \t\t"Enable": true, (esc)
  \t\t"Enable": true, (esc)
  \t\t"Enable": true, (esc)
  \t\t"IANAEnable": true, (esc)
  \t\t"IANAEnable": true, (esc)
  \t\t"IANAEnable": true, (esc)
  \t\t"IAPDEnable": false, (esc)
  \t\t"IAPDEnable": false, (esc)
  \t\t"IAPDEnable": false, (esc)

Check the status of the DHCPv6 pools on the wired bridges by name. The guest
pool needs working Wi-Fi and is checked in ubus-dhcpv6-guest-pool.t:

  $ R "ubus call DHCPv6Server.Pool _get \"{'rel_path':''}\"" | jq -r '.[] | objects | select(has("Alias") and .Alias != "guest") | "\(.Alias) \(.Status)"' | sort
  lan Enabled
  lcm Enabled

Check that aclmanager has expected setup:

  $ R "ubus call ACLManager.Role _get '{\"rel_path\":\"\"}' | jsonfilter -e @[*].Name -e @[*].Alias | sort"
  admin
  cpe-Role-1
  cpe-Role-2
  cpe-Role-3
  cpe-Role-4
  cpe-Role-5
  cpe-Role-6
  cwmp
  cwmpd
  operator
  tr181-vrrp
  untrusted

Check that Users.Role component has expected setup:

  $ R "ubus call Users.Role _get '{\"rel_path\":\"\"}' | jsonfilter -e @[*].Alias -e @[*].RoleName | sort"
  acl
  acl-role
  admin
  admin-role
  bus-access
  bus-access-role
  guest
  guest-role
  tr181-vrrp
  tr181-vrrp-role
  untrusted
  untrusted-role

Check that we've correct hostname and release info:

  $ R "ubus -S call system board | jsonfilter -e '@.hostname' -e '@.release.distribution'"
  prplOS.lan
  prplOS
