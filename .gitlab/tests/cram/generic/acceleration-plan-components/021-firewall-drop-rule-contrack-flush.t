Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Add a host route for the testbed WAN IP via the DUT (overrides the directly-connected
route so that traffic sourced from the LAN IF is forwarded through the DUT):

  $ sudo ip route add $TESTBED_WAN_IP via $TARGET_LAN_IP dev $TESTBED_LAN_INTERFACE 2>/dev/null; true

Override ip routing policy so outgoing packets to $TESTBED_WAN_IP exit via the LAN
interface (bypassing the local-table loopback shortcut), while packets arriving on the
WAN interface are still delivered to local sockets. Without this, Linux routes all
traffic to a locally-assigned IP via lo, so the DUT never sees it:

  $ TESTBED_WAN_IFACE=$(ip -4 addr | grep " $TESTBED_WAN_IP/" | awk '{print $NF}')
  $ sudo ip rule del pref 0 2>/dev/null; true
  $ sudo ip rule add pref 1 iif $TESTBED_WAN_IFACE to $TESTBED_WAN_IP lookup local 2>/dev/null; true
  $ sudo ip rule add pref 2 to $TESTBED_WAN_IP lookup main 2>/dev/null; true
  $ sudo ip rule add pref 3 lookup local 2>/dev/null; true

Switch to WAN2LAN_Custom policy so that traffic goes through the Custom_Out chain.
Policy.2 (WAN2LAN_medium) must be disabled first to avoid interference:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Policy.2.Enable=0\"'" > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Policy.4.Enable=1\"'" > /dev/null; sleep 1

Set up control accept rule (port 2107) and listener that remain active throughout all
test cases. Its conntrack entry (dport=2107) is unaffected by flushes for other rules:

  $ printf "\
  > ba-cli 'Firewall.Chain.Custom_Out.Rule+{Alias=\"ct-fw-ctrl\"}'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-ctrl.Protocol=6'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-ctrl.DestPort=2107'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-ctrl.IPVersion=4'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-ctrl.Target=\"Accept\"'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-ctrl.Log=1'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-ctrl.Order=11'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-ctrl.SourceIP=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-ctrl.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" > /dev/null; sleep 1

  $ nc -l -p 2107 > /dev/null 2>&1 &
  $ sleep 1
  $ nc -w 300 -s $TARGET_LAN_TEST_HOST $TESTBED_WAN_IP 2107 > /dev/null 2>&1 &
  $ sleep 2

Verify control conntrack entry is present:

  $ R "i=0; n=0; while [ \$i -lt 10 ]; do n=\$(conntrack -L -p tcp --src $TARGET_LAN_TEST_HOST --dst $TESTBED_WAN_IP --dport 2107 2>/dev/null | wc -l); [ \$n -ge 1 ] && break; i=\$((i+1)); sleep 1; done; [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

  $ R "iptables -L FORWARD_L_Custom_Out -nv | grep ACCEPT | grep tcp | grep dpt:2107 | wc -l"
  1

Testing Drop rule adding should drop the previously allowed traffic:
Enable the accept rule first to flow the traffic:

Create accept rule to start the traffic:

  $ printf "\
  > ba-cli 'Firewall.Chain.Custom_Out.Rule+{Alias=\"ct-fw-test2\"}'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-test2.Protocol=6'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-test2.DestPort=2115'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-test2.IPVersion=4'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-test2.Target=\"Accept\"'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-test2.Log=1'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-test2.Order=12'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-test2.SourceIP=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-test2.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" > /dev/null; sleep 1

  $ nc -l -p 2115 > /dev/null 2>&1 &
  $ sleep 1
  $ nc -w 60 -s $TARGET_LAN_TEST_HOST $TESTBED_WAN_IP 2115 > /dev/null 2>&1 &
  $ sleep 2

Verify port 2115 entry present:

  $ R "i=0; n=0; while [ \$i -lt 10 ]; do n=\$(conntrack -L -p tcp --src $TARGET_LAN_TEST_HOST --dst $TESTBED_WAN_IP --dport 2115 2>/dev/null | wc -l); [ \$n -ge 1 ] && break; i=\$((i+1)); sleep 1; done; [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

Adding a drop rule so the conntrack flush can happen on preiously allowed traffic:

  $ printf "\
  > ba-cli 'Firewall.Chain.Custom_Out.Rule+{Alias=\"ct-fw-drop\"}'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-drop.Protocol=6'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-drop.DestPort=2115'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-drop.IPVersion=4'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-drop.Target=\"Drop\"'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-drop.Log=1'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-drop.Order=11'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-drop.SourceIP=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'Firewall.Chain.Custom_Out.Rule.ct-fw-drop.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" > /dev/null; sleep 1

Check that FORWARD_L_Custom_Out rule for port 2115 is Added:

  $ R "iptables -L FORWARD_L_Custom_Out -nv | grep DROP | grep tcp | grep dpt:2115 | wc -l"
  1

Verify port 2115 conntrack entry was flushed after Drop rule added, while control (2107) survived:

  $ R "conntrack -L -p tcp --src $TARGET_LAN_TEST_HOST --dst $TESTBED_WAN_IP --dport 2115 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TARGET_LAN_TEST_HOST --dst $TESTBED_WAN_IP --dport 2107 2>/dev/null | wc -l"
  1

  $ pkill -f 'nc.*2115' 2>/dev/null; true

Remove rules, clean up nc processes, and restore original policy and routing state:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Chain.Custom_Out.Rule.ct-fw-test2-\"'" > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Chain.Custom_Out.Rule.ct-fw-ctrl-\"'" > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Chain.Custom_Out.Rule.ct-fw-drop-\"'" > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Policy.4.Enable=0\"'" > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Policy.2.Enable=1\"'" > /dev/null; sleep 1
  $ pkill -f 'nc.*2107' 2>/dev/null; true
  $ sudo ip route del $TESTBED_WAN_IP via $TARGET_LAN_IP dev $TESTBED_LAN_INTERFACE 2>/dev/null; true
  $ sudo ip rule del pref 1 2>/dev/null; true
  $ sudo ip rule del pref 2 2>/dev/null; true
  $ sudo ip rule del pref 3 2>/dev/null; true
  $ sudo ip rule add pref 0 lookup local 2>/dev/null; true
