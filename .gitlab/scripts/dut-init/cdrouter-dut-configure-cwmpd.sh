#!/bin/bash

ssh "root@$TARGET_LAN_IP" "i=200; while ! ba-cli 'ManagementServer.?0' 2>/dev/null | grep -q '^ManagementServer\.'; do i=\$((i - 1)); [ \"\$i\" -gt 0 ] || exit 1; sleep 1; done"
ssh "root@$TARGET_LAN_IP" "ba-cli 'ManagementServer.X_PRPLWARE-COM_FreqConnectionRequest=60'"
ssh "root@$TARGET_LAN_IP" "ba-cli 'ManagementServer.X_PRPLWARE-COM_MaxConnectionRequest=10000'"
