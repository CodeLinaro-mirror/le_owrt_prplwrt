Skip on QEMU x86-64 until the conntrack flush tests run reliably there:

  $ if [ "$DUT_BOARD" = "qemu-x86-64" ]; then exit 80; fi

Create R alias and set WAN IP:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Set up control portmapping (port 5006) that remains active throughout all test cases.
Its replysrcport (5006) is distinct from those being flushed (5002, 5004, 5003):

  $ printf "
  > ba-cli 'NAT.PortMapping+{Alias=\"ct-pm-ctrl\"}'
  > ba-cli 'NAT.PortMapping.ct-pm-ctrl.ExternalPort=5006'
  > ba-cli 'NAT.PortMapping.ct-pm-ctrl.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'NAT.PortMapping.ct-pm-ctrl.InternalClient=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'NAT.PortMapping.ct-pm-ctrl.InternalPort=12348'
  > ba-cli 'NAT.PortMapping.ct-pm-ctrl.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortMapping.ct-pm-ctrl.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1
  $ nc -l -p 12348 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ ctrl_pids="$ctrl_pids $!"
  $ sleep 1
  $ nc -w 300 -s $TESTBED_WAN_IP $TARGET_WAN_IP 5006 > /dev/null 2>&1 &
  $ ctrl_pids="$ctrl_pids $!"
  $ sleep 2

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5006 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

Create portmapping on TCP port 5002 (delete case):

  $ printf "
  > ba-cli 'NAT.PortMapping+{Alias=\"ct-pm-test\"}'
  > ba-cli 'NAT.PortMapping.ct-pm-test.ExternalPort=5002'
  > ba-cli 'NAT.PortMapping.ct-pm-test.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'NAT.PortMapping.ct-pm-test.InternalClient=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'NAT.PortMapping.ct-pm-test.InternalPort=12347'
  > ba-cli 'NAT.PortMapping.ct-pm-test.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortMapping.ct-pm-test.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1

Establish TCP connection through portmapping (keep open until after assertions):

  $ nc -l -p 12347 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 1
  $ nc -w 60 -s $TESTBED_WAN_IP $TARGET_WAN_IP 5002 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

Verify both primary (5002) and control (5006) conntrack entries present:

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5002 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5006 2>/dev/null | wc -l"
  1

Remove portmapping:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortMapping.ct-pm-test-\"'" < /dev/null > /dev/null; sleep 2

Verify port 5002 conntrack entry was flushed but control (5006) survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5002 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5006 2>/dev/null | wc -l"
  1

  $ kill $nc_pids 2>/dev/null; nc_pids=; sleep 2

Create portmapping on external port 5004 (disable case):

  $ printf "
  > ba-cli 'NAT.PortMapping+{Alias=\"ct-pm-test2\"}'
  > ba-cli 'NAT.PortMapping.ct-pm-test2.ExternalPort=5004'
  > ba-cli 'NAT.PortMapping.ct-pm-test2.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'NAT.PortMapping.ct-pm-test2.InternalClient=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'NAT.PortMapping.ct-pm-test2.InternalPort=12347'
  > ba-cli 'NAT.PortMapping.ct-pm-test2.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortMapping.ct-pm-test2.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" < /dev/null > /dev/null; sleep 1

  $ nc -l -p 12347 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 1
  $ nc -w 60 -s $TESTBED_WAN_IP $TARGET_WAN_IP 5004 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

Verify both primary (5004) and control (5006) present before disable:

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5004 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5006 2>/dev/null | wc -l"
  1

Disable portmapping:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortMapping.ct-pm-test2.Enable=0\"'" < /dev/null > /dev/null; sleep 2

Verify port 5004 conntrack entry flushed after disable, control (5006) survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5004 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5006 2>/dev/null | wc -l"
  1

  $ kill $nc_pids 2>/dev/null; nc_pids=; sleep 2

Re-enable and verify conntrack flush on ExternalPort change:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortMapping.ct-pm-test2.Enable=1\"'" < /dev/null > /dev/null; sleep 1

  $ nc -l -p 12347 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 1
  $ nc -w 60 -s $TESTBED_WAN_IP $TARGET_WAN_IP 5004 > /dev/null 2>&1 &
  $ nc_pids="$nc_pids $!"
  $ sleep 2

Verify primary (5004) and control (5006) present before port change:

  $ R "i=0; n=0
  > while [ \$i -lt 10 ]; do
  >   n=\$(conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5004 2>/dev/null | wc -l)
  >   [ \$n -ge 1 ] && break
  >   i=\$((i+1))
  >   sleep 1
  > done
  > [ \$n -ge 1 ] && echo entry-present || echo entry-count=\$n"
  entry-present

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5006 2>/dev/null | wc -l"
  1

Change ExternalPort while keeping connection open — flushes the pre-change (port 5004) entries:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortMapping.ct-pm-test2.ExternalPort=5003\"'" < /dev/null > /dev/null; sleep 2

Verify conntrack for old port 5004 was flushed but control (5006) survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5004 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 5006 2>/dev/null | wc -l"
  1

Remove portmappings and clean up:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortMapping.ct-pm-test2-\"'" < /dev/null > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortMapping.ct-pm-ctrl-\"'" < /dev/null > /dev/null
  $ kill $nc_pids $ctrl_pids 2>/dev/null; true
