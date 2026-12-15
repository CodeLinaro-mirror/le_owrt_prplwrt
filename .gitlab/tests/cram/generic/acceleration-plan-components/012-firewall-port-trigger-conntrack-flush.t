Skip on QEMU x86-64 until the conntrack flush tests run reliably there:

  $ if [ "$DUT_BOARD" = "qemu-x86-64" ]; then exit 80; fi

Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Set up control port trigger (rule port 8002) that remains active throughout all test cases.
Its flush expression (replysrcport==8002) is distinct from those of the tested rules (8000, 8001):

  $ printf "\
  > ba-cli 'NAT.PortTrigger+{Alias=\"ct-pt-ctrl\"}'
  > ba-cli 'NAT.PortTrigger.ct-pt-ctrl.Port=6002'
  > ba-cli 'NAT.PortTrigger.ct-pt-ctrl.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortTrigger.ct-pt-ctrl.AutoDisableDuration=300'
  > ba-cli 'NAT.PortTrigger.ct-pt-ctrl.Rule+{Alias=\"ct-pt-ctrl-rule\"}'
  > ba-cli 'NAT.PortTrigger.ct-pt-ctrl.Rule.ct-pt-ctrl-rule.Port=8002'
  > ba-cli 'NAT.PortTrigger.ct-pt-ctrl.Rule.ct-pt-ctrl-rule.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortTrigger.ct-pt-ctrl.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1

Check that NFQUEUE rule is present on trigger port 6002:

  $ R "iptables -L FORWARD_PortTrigger -n | grep 6002 | wc -l"
  1

Add route for outbound TCP trigger:

  $ sudo ip route add 10.10.10.10/32 via $TARGET_LAN_IP dev $TESTBED_LAN_INTERFACE 2>/dev/null; true

  $ curl --silent --output /dev/null --max-time 2 http://10.10.10.10:6002; sleep 2

  $ R "iptables -L FORWARD_PortTrigger -n | grep 8002 | wc -l"
  2

  $ nc -l -p 8002 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ ctrl_pids="$ctrl_pids $!"
  $ sleep 1
  $ timeout 60 nc -w 60 -s $TESTBED_WAN_IP $TARGET_WAN_IP 8002 > /dev/null 2>&1 &
  $ ctrl_pids="$ctrl_pids $!"
  $ sleep 2

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8002 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

Configure primary port trigger on rule port 8000 (delete case):

  $ printf "\
  > ba-cli 'NAT.PortTrigger+{Alias=\"ct-pt-test\"}'
  > ba-cli 'NAT.PortTrigger.ct-pt-test.Port=6000'
  > ba-cli 'NAT.PortTrigger.ct-pt-test.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortTrigger.ct-pt-test.AutoDisableDuration=300'
  > ba-cli 'NAT.PortTrigger.ct-pt-test.Rule+{Alias=\"ct-pt-rule\"}'
  > ba-cli 'NAT.PortTrigger.ct-pt-test.Rule.ct-pt-rule.Port=8000'
  > ba-cli 'NAT.PortTrigger.ct-pt-test.Rule.ct-pt-rule.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortTrigger.ct-pt-test.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1

Check that NFQUEUE rule is present on trigger port 6000:

  $ R "iptables -L FORWARD_PortTrigger -n | grep 6000 | wc -l"
  1

Trigger port trigger rule on port 6000:

  $ curl --silent --output /dev/null --max-time 2 http://10.10.10.10:6000; sleep 2

Check that inbound rules for port 8000 were dynamically created:

  $ R "iptables -L FORWARD_PortTrigger -n | grep 8000 | wc -l"
  2

Establish TCP connection on port 8000 (keep open until after conntrack assertions):

  $ nc -l -p 8000 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 1
  $ timeout 15 nc -s $TESTBED_WAN_IP $TARGET_WAN_IP 8000 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

Verify both primary (8000) and control (8002) conntrack entries are present:

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8000 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8002 2>/dev/null | wc -l"
  1

Delete port trigger while keeping connection open:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortTrigger.ct-pt-test-\"'" < /dev/null > /dev/null; sleep 2

Check that FORWARD_PortTrigger rules for port 8000 are gone:

  $ R "iptables -L FORWARD_PortTrigger -n | grep 8000 | wc -l"
  0

Verify port 8000 conntrack entry was flushed but control (8002) entry survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8000 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8002 2>/dev/null | wc -l"
  1

  $ kill $nc_pids 2>/dev/null; nc_pids=

Configure port trigger on rule port 8001 (disable case):

  $ printf "\
  > ba-cli 'NAT.PortTrigger+{Alias=\"ct-pt-test2\"}'
  > ba-cli 'NAT.PortTrigger.ct-pt-test2.Port=6000'
  > ba-cli 'NAT.PortTrigger.ct-pt-test2.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortTrigger.ct-pt-test2.AutoDisableDuration=300'
  > ba-cli 'NAT.PortTrigger.ct-pt-test2.Rule+{Alias=\"ct-pt-rule2\"}'
  > ba-cli 'NAT.PortTrigger.ct-pt-test2.Rule.ct-pt-rule2.Port=8001'
  > ba-cli 'NAT.PortTrigger.ct-pt-test2.Rule.ct-pt-rule2.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortTrigger.ct-pt-test2.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1

  $ curl --silent --output /dev/null --max-time 2 http://10.10.10.10:6000; sleep 2

  $ R "iptables -L FORWARD_PortTrigger -n | grep 8001 | wc -l"
  2

Establish TCP connection on port 8001 (keep open until after conntrack assertions):

  $ nc -l -p 8001 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 1
  $ timeout 15 nc -s $TESTBED_WAN_IP $TARGET_WAN_IP 8001 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

Verify both primary (8001) and control (8002) entries are present before disable:

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8001 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8002 2>/dev/null | wc -l"
  1

Disable port trigger while keeping connection open:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortTrigger.ct-pt-test2.Enable=0\"'" < /dev/null > /dev/null; sleep 2

Check that FORWARD_PortTrigger rules for port 8001 are gone:

  $ R "iptables -L FORWARD_PortTrigger -n | grep 8001 | wc -l"
  0

Verify port 8001 conntrack entry was flushed but control (8002) entry survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8001 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8002 2>/dev/null | wc -l"
  1

  $ kill $nc_pids 2>/dev/null; nc_pids=

Re-enable ct-pt-test2 and verify conntrack flush on Port (trigger port) change:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortTrigger.ct-pt-test2.Enable=1\"'" < /dev/null > /dev/null; sleep 1
  $ curl --silent --output /dev/null --max-time 2 http://10.10.10.10:6000; sleep 2

  $ nc -l -p 8001 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 1
  $ timeout 15 nc -s $TESTBED_WAN_IP $TARGET_WAN_IP 8001 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8001 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

Change trigger port (Port) while keeping connection open — flushes pre-change entries:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortTrigger.ct-pt-test2.Port=6001\"'" < /dev/null > /dev/null; sleep 2

Verify pre-change port 8001 conntrack entry was flushed but control (8002) survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8001 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8002 2>/dev/null | wc -l"
  1

  $ kill $nc_pids 2>/dev/null; nc_pids=

Remove all port triggers, control, and route:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortTrigger.ct-pt-test2-\"'" < /dev/null > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortTrigger.ct-pt-ctrl-\"'" < /dev/null > /dev/null
  $ kill $nc_pids $ctrl_pids 2>/dev/null; true
  $ sudo ip route del 10.10.10.10/32 via $TARGET_LAN_IP dev $TESTBED_LAN_INTERFACE 2>/dev/null; true
