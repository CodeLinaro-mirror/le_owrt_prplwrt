Verify per-neighbor AFISAFI.NextHop for IPv4 and IPv6 over one IPv4 BGP session.
Check the attributes received by the peer, including an existing gateway that
must be overridden, and restore automatic selection by clearing NextHop.

  $ if [ "$DUT_BOARD" = "qemu-x86-64" ]; then exit 80; fi
  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ . "${TESTDIR}/script_functions_routing.sh"
  $ bgp=Device.Routing.X_PRPLWARE-COM_BGP
  $ cfg=$bgp.Config.cram-nexthop
  $ afi=$cfg.Neighbor.peer.AFISAFI
  $ saved_enable=$(get_param "$bgp.Enable")
  $ peer_socket=$PWD/bgp-next-hop.ctl

Prepare routes and a dual-stack peer. Use a separate control socket so this
peer can be stopped without affecting other testbed routing processes.

  $ R "ip -6 addr add fd00:10::1/64 dev br-lan nodad"
  $ sudo ip -6 addr add fd00:10::2/64 dev "$TESTBED_LAN_INTERFACE" nodad
  $ R "ip route add blackhole 198.18.1.0/24; ip route add 198.18.2.0/24 via 192.168.1.254 dev br-lan; ip -6 route add blackhole 2001:db8:100::/64"
  $ sudo bird -c "$TESTDIR/conf/routing/bgp_next_hop.bird2.conf" -s "$peer_socket" -P "$PWD/bgp-next-hop.pid"
  $ R "ba-cli '$bgp.Config.+{Alias=\"cram-nexthop\", AS=65000, RouterID=\"192.168.1.1\"}'" >/dev/null
  $ R "ba-cli '$cfg.Timers.ConnectRetryInterval=1'" >/dev/null
  $ R "ba-cli '$cfg.Neighbor.+{Alias=\"peer\", RemoteAddress=\"192.168.1.2\", RemoteAS=65001}'" >/dev/null
  $ R "ba-cli '$afi.+{Alias=\"v4\", Type=\"IPv4Unicast\", Enable=true}'" >/dev/null
  $ R "ba-cli '$afi.+{Alias=\"v6\", Type=\"IPv6Unicast\", Enable=true}'" >/dev/null
  $ R "ba-cli '$cfg.Neighbor.peer.ApplyFilters.DefaultExportDisposition=AcceptRoute'" >/dev/null
  $ R "ba-cli '$cfg.Neighbor.peer.Enable=true'" >/dev/null
  $ R "ba-cli '$cfg.Enable=true'" >/dev/null
  $ R "ba-cli '$bgp.Enable=true'" >/dev/null
  $ wait_bgp_session cram-nexthop peer Established

Poll the received BGP attribute, independently of the CPE configuration/status.
For IPv6 compare the global next hop; BIRD may also advertise a link-local one.

  $ wait_peer_next_hop() {
  >   for attempt in $(seq 0 "$ROUTING_WAIT_TIMEOUT"); do
  >     actual=$(sudo birdc -s "$peer_socket" "show route all for $1" | awk '/BGP.next_hop:/ {print $2}')
  >     [ "$actual" = "$2" ] && return 0
  >     sleep 1
  >   done
  >   echo "Next hop for $1: expected $2, got $actual"
  >   return 1
  > }
  $ wait_peer_next_hop 198.18.1.0/24 192.168.1.1
  $ wait_peer_next_hop 198.18.2.0/24 192.168.1.254
  $ wait_peer_next_hop 2001:db8:100::/64 fd00:10::1

Set independent IPv4 and IPv6 next hops on an established session.

  $ R "ba-cli '$afi.v4.NextHop=192.168.1.10'" >/dev/null
  $ R "ba-cli '$afi.v6.NextHop=fd00:10::10'" >/dev/null
  $ wait_peer_next_hop 198.18.1.0/24 192.168.1.10
  $ wait_peer_next_hop 198.18.2.0/24 192.168.1.10
  $ wait_peer_next_hop 2001:db8:100::/64 fd00:10::10

Reject an address of the wrong family and a prefix instead of an address.
The previously accepted value must remain intact.

  $ R "ba-cli '$afi.v4.NextHop=fd00:10::10'" | grep 'invalid value'
  ERROR: set Device.Routing.X_PRPLWARE-COM_BGP.Config.cram-nexthop.Neighbor.peer.AFISAFI.v4.NextHop failed (10 - invalid value)
  $ R "ba-cli '$afi.v6.NextHop=192.168.1.10'" | grep 'invalid value'
  ERROR: set Device.Routing.X_PRPLWARE-COM_BGP.Config.cram-nexthop.Neighbor.peer.AFISAFI.v6.NextHop failed (10 - invalid value)
  $ R "ba-cli '$afi.v4.NextHop=192.168.1.10/24'" | grep 'invalid value'
  ERROR: set Device.Routing.X_PRPLWARE-COM_BGP.Config.cram-nexthop.Neighbor.peer.AFISAFI.v4.NextHop failed (10 - invalid value)
  $ get_param "$afi.v4.NextHop"
  192.168.1.10
  $ get_param "$afi.v6.NextHop"
  fd00:10::10

Clearing both overrides restores the original automatic next hops.

  $ R "ba-cli '$afi.v4.NextHop=\"\"'" >/dev/null
  $ R "ba-cli '$afi.v6.NextHop=\"\"'" >/dev/null
  $ wait_peer_next_hop 198.18.1.0/24 192.168.1.1
  $ wait_peer_next_hop 198.18.2.0/24 192.168.1.254
  $ wait_peer_next_hop 2001:db8:100::/64 fd00:10::1

Stop the peer, restore the BGP configuration and remove the test routes and addresses.

  $ sudo birdc -s "$peer_socket" down >/dev/null
  $ R "ba-cli '$cfg.-'" >/dev/null
  $ R "ba-cli '$bgp.Enable=$saved_enable'" >/dev/null
  $ R "ip route del blackhole 198.18.1.0/24"
  $ R "ip route del 198.18.2.0/24 via 192.168.1.254 dev br-lan"
  $ R "ip -6 route del blackhole 2001:db8:100::/64"
  $ R "ip -6 addr del fd00:10::1/64 dev br-lan"
  $ sudo ip -6 addr del fd00:10::2/64 dev "$TESTBED_LAN_INTERFACE"
