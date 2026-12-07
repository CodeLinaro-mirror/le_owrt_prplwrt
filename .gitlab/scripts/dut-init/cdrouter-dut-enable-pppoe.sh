#!/bin/bash

ssh root@$TARGET_LAN_IP "i=200; while ! ba-cli 'WANManager.?0' 2>/dev/null | grep -q '^WANManager\.'; do i=\$((i - 1)); [ \"\$i\" -gt 0 ] || exit 1; sleep 1; done"
ssh root@$TARGET_LAN_IP "ba-cli WANManager.WAN.Ethernet_PPP.Intf.1.Type=\"untagged\""
ssh root@$TARGET_LAN_IP "ba-cli 'WANManager.setWANMode(WANMode=\"Ethernet_PPP\")'"
