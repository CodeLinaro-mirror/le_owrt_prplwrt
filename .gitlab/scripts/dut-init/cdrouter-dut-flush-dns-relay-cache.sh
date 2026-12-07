#!/bin/bash

ssh "root@$TARGET_LAN_IP" "i=180; while ! ba-cli 'DNS.Relay.Config.1.?0' 2>/dev/null | grep -q '^DNS\.Relay\.Config\.1\.'; do i=\$((i - 1)); [ \"\$i\" -gt 0 ] || exit 1; sleep 1; done"
ssh "root@$TARGET_LAN_IP" "ba-cli 'DNS.Relay.Config.[Alias==\"lo\"].FlushCache()'"
ssh "root@$TARGET_LAN_IP" "ba-cli 'DNS.Relay.Config.[Alias==\"lan\"].FlushCache()'"
