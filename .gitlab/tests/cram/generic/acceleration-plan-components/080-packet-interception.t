Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check PacketInterception root datamodel and Status:

  $ R "ba-cli -l PacketInterception.Status?" | awk NF
  Disabled

Check that no iptables rules are being configured:

  $ R "iptables -t mangle -L INTERCEPT_Forward"
  Chain INTERCEPT_Forward (0 references)
  target     prot opt source               destination         

Enable interception of packets and check Status:

  $ R "ba-cli -l PacketInterception.Enable=True" | awk NF
  1

  $ R "ba-cli -l PacketInterception.Status?" | awk NF
  Enabled

Add a new CommunicationConfig

  $ R "ba-cli -j -l 'PacketInterception.CommunicationConfig.Socket.+{Alias=\"test_socket\",Enable=true,URI=\"/var/run/packetinterception/test_sock\"}'" | sed '/^$/d' ; sleep 2
  {"PacketInterception.CommunicationConfig.Socket.1.":{"Alias":"test_socket"}}

Add a new Intercept

  $ R "ba-cli -j -l 'PacketInterception.Interception.3.Intercept.+{Alias=\"test\",Enable=true,Condition=\"DNS\",NumberOfPackets=1,PacketHandler=\"default_handler\"}'" | sed '/^$/d' ; sleep 2
  {"PacketInterception.Interception.3.Intercept.2.":{"Alias":"test"}}

Add the new CommunicationConfig to the Intercept

  $ R "ba-cli -j -l 'PacketInterception.Interception.3.Intercept.2.CommunicationConfig.+{Alias=\"test_socket\",Priority=1,CommunicationConfig=\"test_socket\"}'" | sed '/^$/d' ; sleep 2
  {"PacketInterception.Interception.3.Intercept.2.CommunicationConfig.1.":{"Alias":"test_socket"}}

Check that iptables rule are correct

  $ R "iptables -t mangle -L INTERCEPT_Output"
  Chain INTERCEPT_Output (1 references)
  target     prot opt source               destination         
  RETURN     all  --  anywhere             prplOS.lan          
  NFQUEUE    udp  --  anywhere             anywhere             connbytes 0:1 connbytes mode packets connbytes direction original udp dpt:domain NFQUEUE num 2

Send out one DNS packet

  $ R nslookup -type=A example.com. 8.8.8.8 | grep Server
  Server:		8.8.8.8

Check that packet was intercepted using the Stats

  $ R "ba-cli -l PacketInterception.PacketHandler.1.Stats.NrOfPacketsReceived?" | awk NF
  1

  $ R "ba-cli -l PacketInterception.PacketHandler.1.Stats.NrOfPacketsAccepted?" | awk NF
  1

Disable interception of packets:

  $ R "ba-cli -l PacketInterception.Enable=False" | awk NF
  0

Check that no interception is being configured:

  $ R "iptables -t mangle -L INTERCEPT_Output"
  Chain INTERCEPT_Output (0 references)
  target     prot opt source               destination         
