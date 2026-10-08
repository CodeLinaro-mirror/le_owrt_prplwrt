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

DNS class A query from runner (LAN client) for a non-existing domain
  $ nslookup -timeout=1 -type=A this-domain-does-not-exist.invalid ${TARGET_LAN_IP}
  Server:\t\t192.168.1.1 (esc)
  Address:\t192.168.1.1#53 (esc)
  
  ** server can't find this-domain-does-not-exist.invalid: NXDOMAIN
  
  [1]

DNS class AAAA query for a non-existing domain
  $ nslookup -timeout=1 -type=AAAA this-domain-does-not-exist.invalid ${TARGET_LAN_IP}
  Server:\t\t192.168.1.1 (esc)
  Address:\t192.168.1.1#53 (esc)
  
  ** server can't find this-domain-does-not-exist.invalid: NXDOMAIN
  
  [1]

Configure unresponsive DNS servers as the first three forwarders
  $ R "ba-cli -l  'protected; DNS.Relay.Config.lan.DNSMode=Static; DNS.Relay.Config.lan.IPv6DNSMode=Static' | grep -v '>' | awk NF"
  Static
  Static

  $ R "ba-cli -l DNS.Relay.Forwarding.+{ Alias=test-ko-1, DNSServer=192.168.101.1, Enable=1, Interface=Device.Logical.Interface.1., Type=Static} | awk NF"
  test-ko-1

  $ R "ba-cli -l DNS.Relay.Forwarding.test-ko-1.Status? | awk NF"
  Enabled

  $ R "ba-cli -l DNS.Relay.Forwarding.+{ Alias=test-ko-2, DNSServer=192.168.102.1, Enable=1, Interface=Device.Logical.Interface.1., Type=Static} | awk NF"
  test-ko-2

  $ R "ba-cli -l DNS.Relay.Forwarding.test-ko-2.Status? | awk NF"
  Enabled

  $ R "ba-cli -l DNS.Relay.Forwarding.+{ Alias=test-ko-3, DNSServer=192.168.103.1, Enable=1, Interface=Device.Logical.Interface.1., Type=Static} | awk NF"
  test-ko-3

  $ R "ba-cli -l DNS.Relay.Forwarding.test-ko-3.Status? | awk NF"
  Enabled

Configure a valid DNS server as the fourth one

  $ R "ba-cli -l DNS.Relay.Forwarding.+{ Alias=test-ok, DNSServer=8.8.8.8, Enable=1, Interface=Device.Logical.Interface.1., Type=Static} | awk NF"
  test-ok

  $ R "ba-cli -l DNS.Relay.Forwarding.test-ok.Status? | awk NF"
  Enabled

Check dns-up netmodel flag
  $ R "ba-cli -l 'NetModel.Intf.ip-wan.Flags?' | awk NF"
  .*dns-up.* (re)

Send 4 DNS queries (only class A). The 3 first ones should timeout and the 4th one should succeed
  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.be ${TARGET_LAN_IP}
  ;; communications error to 192.168.1.1#53: timed out
  ;; no servers could be reached
  
  [1]

  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.be ${TARGET_LAN_IP}
  ;; communications error to 192.168.1.1#53: timed out
  ;; no servers could be reached
  
  [1]

  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.be ${TARGET_LAN_IP}
  ;; communications error to 192.168.1.1#53: timed out
  ;; no servers could be reached
  
  [1]

Check that DNS query succeeds since the fourth server is valid
  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.be ${TARGET_LAN_IP}
  Server:\t\t192.168.1.1 (esc)
  Address:\t192.168.1.1#53 (esc)
  
  Non-authoritative answer:
  Name:\twww.google.be (esc)
  Address: .* (re)
  

Check failback mechanism: disable the 2 middle servers

  $ R "ba-cli -l DNS.Relay.Forwarding.test-ko-2.Enable=0 | awk NF"
  0
  $ R "ba-cli -l DNS.Relay.Forwarding.test-ko-3.Enable=0 | awk NF"
  0

  $ R "ba-cli -l DNS.Relay.Config.lan.MaxRetries=2 | awk NF"
  2

First DNS query should fail (first server is KO)
  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.it ${TARGET_LAN_IP}
  ;; communications error to 192.168.1.1#53: timed out
  ;; no servers could be reached
  
  [1]

Second DNS query to the same forwarder should fail (retry = 1)
  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.it ${TARGET_LAN_IP}
  ;; communications error to 192.168.1.1#53: timed out
  ;; no servers could be reached
  
  [1]

Third DNS query to the same forwarder should fail (retry = 2)
  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.it ${TARGET_LAN_IP}
  ;; communications error to 192.168.1.1#53: timed out
  ;; no servers could be reached
  
  [1]

Retries are exhausted, so fourth DNS query should use the second server which is OK, so the query should succeed
  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.it ${TARGET_LAN_IP}
  Server:\t\t192.168.1.1 (esc)
  Address:\t192.168.1.1#53 (esc)
  
  Non-authoritative answer:
  Name:\twww.google.it (esc)
  Address: .* (re)
  

Set max retries to 0 and a delay between 5 and 10 seconds for the failback mechanism
  $ R "ba-cli -l DNS.Relay.Config.lan.MaxRetries=0 | awk NF"
  0
  $ R "ba-cli -l DNS.Relay.Config.lan.FailbackMaxTimer=10000 | awk NF"
  10000
  $ R "ba-cli -l DNS.Relay.Config.lan.FailbackMinTimer=5000 | awk NF"
  5000

First DNS query should fail (first server is KO)
  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.co.uk ${TARGET_LAN_IP}
  ;; communications error to 192.168.1.1#53: timed out
  ;; no servers could be reached
  
  [1]

Second server is OK so query should succeed
  $ sleep 1; nslookup -timeout=1 -retry=1 -type=A www.google.co.uk ${TARGET_LAN_IP}
  Server:\t\t192.168.1.1 (esc)
  Address:\t192.168.1.1#53 (esc)
  
  Non-authoritative answer:
  Name:\twww.google.co.uk (esc)
  Address: .* (re)
  

Wait 10 seconds to allow fallback to primary DNS server
  $ sleep 10; nslookup -timeout=1 -retry=1 -type=A www.google.es ${TARGET_LAN_IP}
  ;; communications error to 192.168.1.1#53: timed out
  ;; no servers could be reached
  
  [1]

Tear down

  $ R "ba-cli -l DNS.Relay.Forwarding.test-ko-1- > /dev/null"
  $ R "ba-cli -l DNS.Relay.Forwarding.test-ko-2- > /dev/null"
  $ R "ba-cli -l DNS.Relay.Forwarding.test-ko-3- > /dev/null"
  $ R "ba-cli -l DNS.Relay.Forwarding.test-ok- > /dev/null"
  $ R "ba-cli -l  'protected; DNS.Relay.Config.lan.DNSMode=Dynamic; DNS.Relay.Config.lan.IPv6DNSMode=Dynamic' | grep -v '>' | awk NF"
  Dynamic
  Dynamic

  $ R "ba-cli -l 'DNS.Relay.Config.lan.FailbackMaxTimer=0; DNS.Relay.Config.lan.FailbackMinTimer=0' > /dev/null"
  $ R "ba-cli -l 'DNS.Relay.Config.lan.ResponseTimeout=0; DNS.Relay.Config.lan.MaxRetries=5; DNS.Relay.Config.lan.ForwardingMode=Optimal' > /dev/null"

Let unbound restart with the default configuration
  $ sleep 5
