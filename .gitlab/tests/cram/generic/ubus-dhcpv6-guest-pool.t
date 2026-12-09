SPDX-FileCopyrightText: Copyright (c) 2026 prpl Foundation
The guest bridge has only Wi-Fi ports, and dhcpv6s-manager enables a pool
once its interface has a link-local address. The simulated radios of the QEMU
testbed never get a channel, so br-guest has no carrier there and whether it
holds a link-local address differs from boot to boot:

  $ if [ "$DUT_BOARD" = "qemu-x86-64" ]; then exit 80; fi

Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Query the link-local address of the guest interface.

  $ LLA_OUT=$(R "ba-cli 'Device.IP.Interface.guest.IPv6Address.LLA.IPAddress?' 2>&1")

Get the status of the guest DHCPv6 pool:

  $ POOL_STATUS=$(R "ubus call DHCPv6Server.Pool _get \"{'rel_path':''}\"" | jq -r '.[] | objects | select(.Alias == "guest") | .Status')

The pool must be Enabled with a link-local address and Error_Misconfigured
without:

  $ if echo "$LLA_OUT" | grep -q 'fe80:'; then EXPECTED=Enabled; else EXPECTED=Error_Misconfigured; fi
  $ if [ "$POOL_STATUS" = "$EXPECTED" ]; then echo "guest pool status OK"; else echo "guest pool status $POOL_STATUS, expected $EXPECTED"; fi
  guest pool status OK
