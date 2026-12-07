#!/bin/bash

ssh "root@$TARGET_LAN_IP" "i=200; for o in DHCPv4Client.Client.1 NAT.InterfaceSetting.1 IP.Interface.2 DSLite.InterfaceSetting.1; do while ! ba-cli \"\$o.?0\" 2>/dev/null | grep -q \"^\$o\\.\"; do i=\$((i - 1)); [ \"\$i\" -gt 0 ] || exit 1; sleep 1; done; done"

ssh "root@$TARGET_LAN_IP" "ba-cli 'DHCPv4Client.Client.1.Enable=0'"
ssh "root@$TARGET_LAN_IP" "ba-cli 'IP.Interface.2.IPv4Enable=0'"
ssh "root@$TARGET_LAN_IP" "ba-cli 'Logical.Interface.1.LowerLayers=\"Device.IP.Interface.2.,Device.IP.Interface.7.\"'"
ssh "root@$TARGET_LAN_IP" "ba-cli 'DSLite.InterfaceSetting.1.EndpointAssignmentPrecedence=\"Static\"'"
ssh "root@$TARGET_LAN_IP" "ba-cli 'DSLite.InterfaceSetting.1.{EndpointAddressTypePrecedence=\"FQDN\",EndpointName=\"aftr.prplfoundation.org\",Enable=1}'"
ssh "root@$TARGET_LAN_IP" "ba-cli 'DSLite.Enable=1'"
ssh "root@$TARGET_LAN_IP" "ba-cli 'DSLite.?2'"
