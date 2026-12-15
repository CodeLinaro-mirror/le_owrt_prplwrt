Skip on QEMU x86-64 until the conntrack flush tests run reliably there:

  $ if [ "$DUT_BOARD" = "qemu-x86-64" ]; then exit 80; fi

Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Resolve the WAN interface name from the logical reference:

  $ WAN_IFACE=$(R "ba-cli --less --json 'NetModel.Intf.ip-wan.getFirstParameter(name="NetDevName", flag = "netdev-bound")'" | sed '/^$/d' | tail -n 1 | cut -d'"' -f2)
  $ test -n "$WAN_IFACE"

Set up a TCP control service (port 9091) and listener so a non-test conntrack entry
can be verified to survive the service flush:

  $ printf "\
  > ba-cli 'Firewall.Service+{Alias=\"ct-svc-ctrl\"}'
  > ba-cli 'Firewall.Service.ct-svc-ctrl.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'Firewall.Service.ct-svc-ctrl.Protocol=6'
  > ba-cli 'Firewall.Service.ct-svc-ctrl.DestPort=9091'
  > ba-cli 'Firewall.Service.ct-svc-ctrl.IPVersion=4'
  > ba-cli 'Firewall.Service.ct-svc-ctrl.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1

Check that INPUT_Services rule is present for TCP control service:

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(iptables -L INPUT_Services -nv | grep 'tcp' | grep 'ACCEPT' | grep '$WAN_IFACE' | grep '9091' | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo rule-present || echo rule-count=\$n"
  rule-present

  $ R "iperf3 -s -p 9091 > /dev/null 2>&1 &"; sleep 1
  $ nc -w 300 -s $TESTBED_WAN_IP $TARGET_WAN_IP 9091 > /dev/null 2>&1 &
  $ ctrl_pids="$ctrl_pids $!"
  $ sleep 2

Verify control TCP conntrack entry is present:

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9091 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

Set up service port on 9095 :

  $ printf "\
  > ba-cli 'Firewall.Service+{Alias=\"ct-svc-test1\"}'
  > ba-cli 'Firewall.Service.ct-svc-test1.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'Firewall.Service.ct-svc-test1.Protocol=6'
  > ba-cli 'Firewall.Service.ct-svc-test1.DestPort=9095'
  > ba-cli 'Firewall.Service.ct-svc-test1.IPVersion=4'
  > ba-cli 'Firewall.Service.ct-svc-test1.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1

Check that INPUT_Services rule is present for service ct-svc-test1 (port 9095):

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(iptables -L INPUT_Services -nv | grep 'tcp' | grep 'ACCEPT' | grep '$WAN_IFACE' | grep '9095' | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo rule-present || echo rule-count=\$n"
  rule-present

  $ R "iperf3 -s -p 9095 > /dev/null 2>&1 &"; sleep 1
  $ nc -w 300 -s $TESTBED_WAN_IP $TARGET_WAN_IP 9095 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

Verify control TCP conntrack entry is present :

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9095 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

Delete service so conntrack flow on 9095 is gone and remain on 9091:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Service.ct-svc-test1-\"'" < /dev/null > /dev/null; sleep 2

Verify TCP conntrack entry on port 9095 was flushed after delete, while TCP control survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9095 2>/dev/null | wc -l"
  0

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9091 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

  $ kill $nc_pids 2>/dev/null; nc_pids=

Create service again to verify conntrack flush on disable:

  $ printf "\
  > ba-cli 'Firewall.Service+{Alias=\"ct-svc-test2\"}'
  > ba-cli 'Firewall.Service.ct-svc-test2.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'Firewall.Service.ct-svc-test2.Protocol=6'
  > ba-cli 'Firewall.Service.ct-svc-test2.DestPort=9097'
  > ba-cli 'Firewall.Service.ct-svc-test2.IPVersion=4'
  > ba-cli 'Firewall.Service.ct-svc-test2.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1


Check that INPUT_Services rule is present for service ct-svc-test2 (port 9097):

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(iptables -L INPUT_Services -nv | grep 'tcp' | grep 'ACCEPT' | grep '$WAN_IFACE' | grep '9097' | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo rule-present || echo rule-count=\$n"
  rule-present

  $ R "iperf3 -s -p 9097 > /dev/null 2>&1 &"; sleep 1
  $ nc -w 300 -s $TESTBED_WAN_IP $TARGET_WAN_IP 9097 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

Verify control TCP conntrack entry is present :

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9097 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

Disable service so conntrack flow on 9097 is gone and remain on 9091:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Service.ct-svc-test2.Enable=0\"'" < /dev/null > /dev/null; sleep 2

Verify conntrack entry was flushed after disable, while TCP control survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9097 2>/dev/null | wc -l"
  0

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9091 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

Re-enable service and verify conntrack flush on DestPort parameter change:

  $ kill $nc_pids 2>/dev/null; nc_pids=
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Service.ct-svc-test2.Enable=1\"'" < /dev/null > /dev/null; sleep 1

Restart traffic on port 9097 to generate a fresh conntrack entry:

  $ R "pkill -f 'iperf3.*9097' 2>/dev/null"; sleep 1
  $ R "iperf3 -s -p 9097 > /dev/null 2>&1 &"; sleep 1
  $ nc -w 300 -s $TESTBED_WAN_IP $TARGET_WAN_IP 9097 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

Verify TCP conntrack entry is present :

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9097 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

Change DestPort from 9097 to 9099, flushing entries matched by pre-change expression:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Service.ct-svc-test2.DestPort=9099\"'" < /dev/null > /dev/null; sleep 2

Verify pre-change DestPort 9097 conntrack entry was flushed, TCP control survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9097 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9091 2>/dev/null | wc -l"
  1

  $ kill $nc_pids 2>/dev/null; nc_pids=

Remove service entries and TCP control service:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Service.ct-svc-test2-\"'" < /dev/null > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.Service.ct-svc-ctrl-\"'" < /dev/null > /dev/null
  $ R "pkill -f 'iperf3.*909[157]' 2>/dev/null"; sleep 1
  $ kill $nc_pids $ctrl_pids 2>/dev/null; true
