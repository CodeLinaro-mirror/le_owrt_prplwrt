Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Configure DNS relay on lan interface to StrictOrder with no retry for each DNS forwarder

  $ R "ba-cli -l 'DNS.Relay.Config.lan.ForwardingMode=StrictOrder' | awk NF"
  StrictOrder
  $ R "ba-cli -l 'DNS.Relay.Config.lan.ResponseTimeout=800' | awk NF"
  800
  $ R "ba-cli -l 'DNS.Relay.Config.lan.MaxRetries=0' | awk NF"
  0


Wait for unbound instance for 'lan' interface to restart

  $ sleep 10

  $ R "ba-cli -l  'protected; DNS.Relay.Config.lan.DNSMode=Static; DNS.Relay.Config.lan.IPv6DNSMode=Static' | grep -v '>' | awk NF"
  Static
  Static

Configure one responsive and one unresponsive DNS server

  $ R "ba-cli -l DNS.Relay.Forwarding.+{ Alias=test-ok, DNSServer=8.8.8.8, Enable=1, Interface=Device.Logical.Interface.1., Type=Static} | awk NF"
  test-ok

  $ R "ba-cli -l DNS.Relay.Forwarding.test-ok.Status? | awk NF"
  Enabled

  $ R "ba-cli -l DNS.Relay.Forwarding.+{ Alias=test-ko, DNSServer=192.168.101.1, Enable=1, Interface=Device.Logical.Interface.1., Type=Static} | awk NF"
  test-ko

  $ R "ba-cli -l DNS.Relay.Forwarding.test-ko.Status? | awk NF"
  Enabled

Check dns-up netmodel flag
  $ R "ba-cli -l 'NetModel.Intf.ip-wan.Flags?' | awk NF"
  .*dns-up.* (re)

Configure Forwarders to have the unresponsive server first

  $ R "ba-cli -l DNS.Relay.Config.lan.Forwarders='\"DNS.Relay.Forwarding.test-ko,DNS.Relay.Forwarding.test-ok\"' | awk NF"
  DNS.Relay.Forwarding..* (re)

Send 2 DNS queries. The first one should timeout and the second one should succeed
  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.co.uk ${TARGET_LAN_IP}
  ;; communications error to 192.168.1.1#53: timed out
  ;; no servers could be reached
  
  [1]

Check that DNS query succeeds since the second server is valid
  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.co.uk ${TARGET_LAN_IP}
  Server:\t\t192.168.1.1 (esc)
  Address:\t192.168.1.1#53 (esc)
  
  Non-authoritative answer:
  Name:\twww.google.co.uk (esc)
  Address: .* (re)
  

Tear down

  $ R "ba-cli -l DNS.Relay.Forwarding.test-ko- > /dev/null"
  $ R "ba-cli -l DNS.Relay.Forwarding.test-ok- > /dev/null"
  $ R "ba-cli -l  'protected; DNS.Relay.Config.lan.DNSMode=Dynamic; DNS.Relay.Config.lan.IPv6DNSMode=Dynamic' | grep -v '>' | awk NF"
  Dynamic
  Dynamic

  $ R "ba-cli -l 'DNS.Relay.Config.lan.FailbackMaxTimer=0; DNS.Relay.Config.lan.FailbackMinTimer=0' > /dev/null"
  $ R "ba-cli -l 'DNS.Relay.Config.lan.ResponseTimeout=0; DNS.Relay.Config.lan.MaxRetries=5; DNS.Relay.Config.lan.ForwardingMode=Optimal' > /dev/null"

Let unbound restart with the default configuration
  $ sleep 5