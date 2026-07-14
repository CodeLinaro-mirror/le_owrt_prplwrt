Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check if conntrack tool is enabled in pipeline:

  $ R "which conntrack"
  /usr/sbin/conntrack

Set up control portmapping (port 9099) that remains active throughout all test cases:

  $ printf "
  > ba-cli 'NAT.PortMapping+{Alias=\"ct-dmz-ctrl\"}'
  > ba-cli 'NAT.PortMapping.ct-dmz-ctrl.ExternalPort=9099'
  > ba-cli 'NAT.PortMapping.ct-dmz-ctrl.Interface=\"Device.IP.Interface.2\"'
  > ba-cli 'NAT.PortMapping.ct-dmz-ctrl.InternalClient=\"$TARGET_LAN_TEST_HOST\"'
  > ba-cli 'NAT.PortMapping.ct-dmz-ctrl.InternalPort=9099'
  > ba-cli 'NAT.PortMapping.ct-dmz-ctrl.Protocol=\"TCP\"'
  > ba-cli 'NAT.PortMapping.ct-dmz-ctrl.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" > /dev/null; sleep 1

Establish TCP connection through DMZ rule (keep open until after assertions):

  $ nc -l -p 9099 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ sleep 1
  $ nc -w 60 -s $TESTBED_WAN_IP $TARGET_WAN_IP 9099 > /dev/null 2>&1 &
  $ sleep 2

Verify control conntrack entry is present:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9099 2>/dev/null | wc -l"
  1

Add DMZ host:

  $ printf "\
  > ba-cli 'Firewall.DMZ+{Alias=\"ct-dmz-test\", DestIP=\"$TARGET_LAN_TEST_HOST\"}'
  > ba-cli 'Firewall.DMZ.ct-dmz-test.Interface=\"Device.Logical.Interface.1\"'
  > ba-cli 'Firewall.DMZ.ct-dmz-test.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" > /dev/null; sleep 1

Check that firewall DNAT rule is present:

  $ R "iptables -t nat -L PREROUTING_DMZ | grep $TARGET_LAN_TEST_HOST | wc -l"
  1

Establish TCP connection through DMZ rule (keep open until after assertions):

  $ nc -l -p 8080 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ sleep 1
  $ nc -w 60 -s $TESTBED_WAN_IP $TARGET_WAN_IP 8080 > /dev/null 2>&1 &
  $ sleep 2

Verify both conntrack entries present before removal:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8080 2>/dev/null | wc -l"
  1

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9099 2>/dev/null | wc -l"
  1

Remove DMZ host:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.DMZ.ct-dmz-test-\"'" > /dev/null; sleep 2

Check that firewall DNAT rule is gone:

  $ R "iptables -t nat -L PREROUTING_DMZ | grep $TARGET_LAN_TEST_HOST | wc -l"
  0

Verify DMZ conntrack entry flushed but control portmapping entry survived:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8080 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9099 2>/dev/null | wc -l"
  1

  $ pkill -f 'nc.*8080' 2>/dev/null; true

Add DMZ host again to verify conntrack flush on disable:

  $ printf "
  > ba-cli 'Firewall.DMZ+{Alias=\"ct-dmz-test2\", DestIP=\"$TARGET_LAN_TEST_HOST\"}'
  > ba-cli 'Firewall.DMZ.ct-dmz-test2.Interface=\"Device.Logical.Interface.1\"'
  > ba-cli 'Firewall.DMZ.ct-dmz-test2.Enable=1'
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" > /dev/null; sleep 1

  $ nc -l -p 8080 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ sleep 1
  $ nc -w 60 -s $TESTBED_WAN_IP $TARGET_WAN_IP 8080 > /dev/null 2>&1 &
  $ sleep 2

Verify DMZ entry present before disable:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8080 2>/dev/null | wc -l"
  1

Disable DMZ host (keep connection open until after assertions):

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.DMZ.ct-dmz-test2.Enable=0\"'" > /dev/null; sleep 2

Verify DMZ conntrack entry flushed after disable. Note: control entry (9099) is also flushed
because the DMZ flush expression only matches on Interface and DestIP, not port:
(dstip==<WAN_IP> && replysrcip==<DestIP>) — both entries share these criteria.

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8080 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9099 2>/dev/null | wc -l"
  0

  $ pkill -f 'nc.*8080' 2>/dev/null; true

Re-enable DMZ and verify conntrack flush on SourcePrefix parameter change:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.DMZ.ct-dmz-test2.Enable=1\"'" > /dev/null; sleep 1

  $ nc -l -p 8080 -s $TARGET_LAN_TEST_HOST > /dev/null 2>&1 &
  $ sleep 1
  $ nc -w 60 -s $TESTBED_WAN_IP $TARGET_WAN_IP 8080 > /dev/null 2>&1 &
  $ sleep 2

Verify DMZ entry present before SourcePrefix change:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8080 2>/dev/null | wc -l"
  1

Change SourcePrefix to narrow scope, triggering flush of pre-change (unrestricted) entries:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.DMZ.ct-dmz-test2.SourcePrefix=\\\"1.2.3.4/32\\\"\"'" > /dev/null; sleep 2

Verify pre-change DMZ conntrack entry was flushed:

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 8080 2>/dev/null | wc -l"
  0

  $ R "conntrack -L -p tcp --src $TESTBED_WAN_IP --dst $TARGET_WAN_IP --dport 9099 2>/dev/null | wc -l"
  0

Remove DMZ entry, control portmapping, and clean up nc processes:

  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"Firewall.DMZ.ct-dmz-test2-\"'" > /dev/null
  $ script --command "ssh -t root@$TARGET_LAN_IP 'ba-cli \"NAT.PortMapping.ct-dmz-ctrl-\"'" > /dev/null
  $ pkill -f 'nc.*8080' 2>/dev/null; pkill -f 'nc.*9099' 2>/dev/null; true
