Skip on QEMU x86-64 until the conntrack flush tests run reliably there:

  $ if [ "$DUT_BOARD" = "qemu-x86-64" ]; then exit 80; fi

Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Add a control portmapping and pinhole on port 6024 that remain active throughout all test
cases. Their conntrack entry (dport=6024) is unaffected by flushes for other pinholes:

  $ printf "
  > ba-cli 'NAT.PortMapping+{Alias=\"ct-ph-ctrl-pm\"}'
  > ba-cli 'NAT.PortMapping.ct-ph-ctrl-pm.ExternalPort=6024'
  > ba-cli 'NAT.PortMapping.ct-ph-ctrl-pm.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'NAT.PortMapping.ct-ph-ctrl-pm.InternalClient=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'NAT.PortMapping.ct-ph-ctrl-pm.InternalPort=6024'
  > ba-cli 'NAT.PortMapping.ct-ph-ctrl-pm.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortMapping.ct-ph-ctrl-pm.Enable=1'
  > ba-cli 'Firewall.Pinhole+{Alias=\"ct-ph-ctrl\"}'
  > ba-cli 'Firewall.Pinhole.ct-ph-ctrl.Protocol=6'
  > ba-cli 'Firewall.Pinhole.ct-ph-ctrl.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'Firewall.Pinhole.ct-ph-ctrl.DestIP=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'Firewall.Pinhole.ct-ph-ctrl.DestPort=6024'
  > ba-cli 'Firewall.Pinhole.ct-ph-ctrl.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1

  $ nc -l -p 6024 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ ctrl_pids="$ctrl_pids $!"
  $ sleep 1
  $ nc -w 300 -s $TESTBED_WAN_IP $TARGET_WAN_IP 6024 > /dev/null 2>&1 &
  $ ctrl_pids="$ctrl_pids $!"
  $ sleep 2

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6024 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

Add a portmapping to supply DNAT for port 6022 (delete case):

  $ printf "\
  > ba-cli 'NAT.PortMapping+{Alias=\"ct-ph-pm\"}'
  > ba-cli 'NAT.PortMapping.ct-ph-pm.ExternalPort=6022'
  > ba-cli 'NAT.PortMapping.ct-ph-pm.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'NAT.PortMapping.ct-ph-pm.InternalClient=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'NAT.PortMapping.ct-ph-pm.InternalPort=6022'
  > ba-cli 'NAT.PortMapping.ct-ph-pm.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortMapping.ct-ph-pm.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1

Add pinhole allowing the forwarded traffic to reach the internal host:

  $ printf "\
  > ba-cli 'Firewall.Pinhole+{Alias=\"ct-ph-test\"}'
  > ba-cli 'Firewall.Pinhole.ct-ph-test.Protocol=6'
  > ba-cli 'Firewall.Pinhole.ct-ph-test.DestPort=6022'
  > ba-cli 'Firewall.Pinhole.ct-ph-test.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'Firewall.Pinhole.ct-ph-test.DestIP=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'Firewall.Pinhole.ct-ph-test.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1

Check that FORWARD_Pinhole rule is present:

  $ R "iptables -L FORWARD_Pinhole -n | grep $TARGET_LAN_TEST_HOST | grep 'dpt:6022' | wc -l"
  1

Establish TCP connection through portmapping (keep open until after conntrack assertions):

  $ nc -l -p 6022 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 1
  $ nc -w 60 -s $TESTBED_WAN_IP $TARGET_WAN_IP 6022 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

Verify both primary (6022) and control (6024) conntrack entries are present:

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6022 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6024 2>/dev/null | wc -l"
  1

Kill nc connections and delete pinhole:

  $ kill $nc_pids 2>/dev/null; nc_pids=; sleep 1
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Pinhole.ct-ph-test-\"'" < /dev/null > /dev/null; sleep 2

Check that FORWARD_Pinhole rule is gone:

  $ R "iptables -L FORWARD_Pinhole -n | grep $TARGET_LAN_TEST_HOST | grep 'dpt:6022' | wc -l"
  0

Verify port 6022 conntrack entry flushed after deletion, control (6024) survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6022 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6024 2>/dev/null | wc -l"
  1

Move the portmapping to port 6023 and add pinhole for disable case:

  $ printf "
  > ba-cli 'NAT.PortMapping.ct-ph-pm.ExternalPort=6023'
  > ba-cli 'NAT.PortMapping.ct-ph-pm.InternalPort=6023'
  > ba-cli 'Firewall.Pinhole+{Alias=\"ct-ph-test2\"}'
  > ba-cli 'Firewall.Pinhole.ct-ph-test2.Protocol=6'
  > ba-cli 'Firewall.Pinhole.ct-ph-test2.DestPort=6023'
  > ba-cli 'Firewall.Pinhole.ct-ph-test2.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'Firewall.Pinhole.ct-ph-test2.DestIP=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'Firewall.Pinhole.ct-ph-test2.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1

  $ nc -l -p 6023 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 1
  $ nc -w 60 -s $TESTBED_WAN_IP $TARGET_WAN_IP 6023 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

Verify both primary (6023) and control (6024) present before disable:

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6023 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6024 2>/dev/null | wc -l"
  1

Kill nc connections and disable pinhole:

  $ kill $nc_pids 2>/dev/null; nc_pids=; sleep 1
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Pinhole.ct-ph-test2.Enable=0\"'" < /dev/null > /dev/null; sleep 2

Verify port 6023 conntrack entry flushed after disable, control (6024) survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6023 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6024 2>/dev/null | wc -l"
  1

Re-enable pinhole and verify conntrack flush on DestPort parameter change:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Pinhole.ct-ph-test2.Enable=1\"'" < /dev/null > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortMapping.ct-ph-pm.ExternalPort=6023\"'" < /dev/null > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortMapping.ct-ph-pm.InternalPort=6023\"'" < /dev/null > /dev/null; sleep 1

  $ nc -l -p 6023 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 1
  $ nc -w 60 -s $TESTBED_WAN_IP $TARGET_WAN_IP 6023 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6023 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

Kill nc connections and change DestPort — flushes pre-change entries matched by old expression:

  $ kill $nc_pids 2>/dev/null; nc_pids=; sleep 1
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Pinhole.ct-ph-test2.DestPort=6025\"'" < /dev/null > /dev/null; sleep 2

Verify pre-change port 6023 conntrack entry was flushed but control (6024) survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6023 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 6024 2>/dev/null | wc -l"
  1

Remove secondary pinhole and portmapping:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Pinhole.ct-ph-test2-\"'" < /dev/null > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortMapping.ct-ph-pm-\"'" < /dev/null > /dev/null; sleep 1

Remove control pinhole, control portmapping, and clean up:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Pinhole.ct-ph-ctrl-\"'" < /dev/null > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortMapping.ct-ph-ctrl-pm-\"'" < /dev/null > /dev/null
  $ kill $nc_pids $ctrl_pids 2>/dev/null; true
