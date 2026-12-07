Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Create portmapping:

  $ printf "\
  > ba-cli NAT.PortMapping+{Alias='testing'}
  > ba-cli NAT.PortMapping.testing.ExternalPort=5000
  > ba-cli NAT.PortMapping.testing.Interface=Device.IP.Interface.2.
  > ba-cli NAT.PortMapping.testing.InternalClient=$TARGET_LAN_TEST_HOST
  > ba-cli NAT.PortMapping.testing.InternalPort=12345
  > ba-cli NAT.PortMapping.testing.Protocol=TCP
  > ba-cli NAT.PortMapping.testing.Enable=1
  > " > /tmp/cram
  $ script --command "ssh -t root@$TARGET_LAN_IP '$(cat /tmp/cram)'" > /dev/null

Check that portmapping works:

  $ sudo tcpdump -c 1 -l -n -i $TESTBED_LAN_INTERFACE tcp port 12345 > /tmp/tcpdump-works 2> /dev/null &
  $ sleep 1

  $ echo foo | nc -w 1 10.0.0.2 5000 > /dev/null 2>&1
  [1]

  $ grep -c 12345 /tmp/tcpdump-works
  1

Remove portmapping:

  $ script --command "ssh -t root@$TARGET_LAN_IP ba-cli NAT.PortMapping.testing-" > /dev/null; sleep .5

Check that portmapping doesnt work:

  $ sudo tcpdump -c 1 -l -n -i $TESTBED_LAN_INTERFACE tcp port 12345 > /tmp/tcpdump 2> /dev/null &
  $ sleep 1

  $ echo foo | nc -w 1 10.0.0.2 5000 > /dev/null 2>&1
  [1]

  $ wc -l /tmp/tcpdump
  0 /tmp/tcpdump
