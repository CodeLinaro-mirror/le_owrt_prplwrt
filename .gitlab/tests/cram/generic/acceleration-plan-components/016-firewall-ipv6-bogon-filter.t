Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

These tests exercise the IPv6 bogon filter of Device.Firewall.InterfaceSetting.{i}.
(X_PRPLWARE-COM_IPv6BogonFilter). The filter drops forwarded IPv6 packets with a
bogon source or destination address (fc00::/7, fec0::/10, ::ffff:0:0/96, ::/96,
2001:db8::/32 and 2001:10::/28) that enter or leave the interface of the
InterfaceSetting. The defaults enable it on the WAN entries only.

  $ BOGONS='fc00::/7|fec0::/10|::ffff:0.0.0.0/96| ::/96|2001:db8::/32|2001:10::/28'

Check that the filter is enabled on the WAN entry and disabled on the LAN
entry by default:

  $ R "ba-cli -l Firewall.InterfaceSetting.wan.X_PRPLWARE-COM_IPv6BogonFilter?" | sed '/^$/d'
  1
  $ R "ba-cli -j -l 'protected; Firewall.InterfaceSetting.wan.X_PRPLWARE-COM_IPv6BogonFilterStatus?' | grep -c '\"Enabled\"'"
  1
  $ R "ba-cli -l Firewall.InterfaceSetting.lan.X_PRPLWARE-COM_IPv6BogonFilter?" | sed '/^$/d'
  0

Find the netdev name of the WAN interface:

  $ WAN_IP_INTF=$(R "ba-cli -l 'Logical.Interface.[Alias==\"wan\"].LowerLayers?'" | sed '/^$/d')
  $ WAN_NETDEV=$(R "ba-cli -l '${WAN_IP_INTF}Name?'" | sed '/^$/d')

Check that FORWARD6_InterfaceSettings drops each bogon range on the WAN
netdev, as source and as destination, in and out (6 ranges x 4 rules):

  $ R "ip6tables -S FORWARD6_InterfaceSettings" | grep -- '-j DROP' | grep -E -- "${BOGONS}" | grep -c -- "-[io] ${WAN_NETDEV} "
  24
  $ for r in fc00::/7 fec0::/10 ::ffff:0.0.0.0/96 ' ::/96' 2001:db8::/32 2001:10::/28; do R "ip6tables -S FORWARD6_InterfaceSettings" | grep -- '-j DROP' | grep -c -- "${r} "; done
  4
  4
  4
  4
  4
  4

Check that no bogon range is dropped on the LAN bridge, and that no static
bogon rule is left in FORWARD6_First:

  $ R "ip6tables -S FORWARD6_InterfaceSettings" | grep -E -- "${BOGONS}" | grep -c -- '-[io] br-lan '
  0
  [1]
  $ R "ip6tables -S FORWARD6_First" | grep -c -- 'fc00::/7'
  0
  [1]

Disable the filter on the WAN entry and check that its rules are removed:

  $ script --command "ssh -t root@$TARGET_LAN_IP ba-cli Firewall.InterfaceSetting.wan.X_PRPLWARE-COM_IPv6BogonFilter=0" > /dev/null; sleep 1
  $ R "ba-cli -j -l 'protected; Firewall.InterfaceSetting.wan.X_PRPLWARE-COM_IPv6BogonFilterStatus?' | grep -c '\"Disabled\"'"
  1
  $ R "ip6tables -S FORWARD6_InterfaceSettings" | grep -E -- "${BOGONS}" | grep -c -- "-[io] ${WAN_NETDEV} "
  0
  [1]

Restore the filter to its default (enabled) and check that the rules are back:

  $ script --command "ssh -t root@$TARGET_LAN_IP ba-cli Firewall.InterfaceSetting.wan.X_PRPLWARE-COM_IPv6BogonFilter=1" > /dev/null; sleep 1
  $ R "ba-cli -j -l 'protected; Firewall.InterfaceSetting.wan.X_PRPLWARE-COM_IPv6BogonFilterStatus?' | grep -c '\"Enabled\"'"
  1
  $ R "ip6tables -S FORWARD6_InterfaceSettings" | grep -- '-j DROP' | grep -E -- "${BOGONS}" | grep -c -- "-[io] ${WAN_NETDEV} "
  24
