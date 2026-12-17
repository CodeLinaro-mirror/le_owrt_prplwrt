Set up the remote command:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check that tr181-dhcpv4client runs without CAP_DAC_OVERRIDE (bit 1 of CapEff):

  $ R "awk '/^CapEff:/ { print \$2 }' /proc/\$(pidof tr181-dhcpv4client)/status" > capeff
  $ echo $(( 0x$(cat capeff) & 2 ))
  0

Check that the USP Broker serves the data model tr181-dhcpv4client registers:

  $ R "obuspa -c get Device.DHCPv4.ClientNumberOfEntries"
  Device.DHCPv4.ClientNumberOfEntries => \d+ (re)

Restart obuspa and check that tr181-dhcpv4client registers again, within 120 seconds:

  $ R "/etc/init.d/obuspa restart"
  $ for i in $(seq 24); do sleep 5; R "obuspa -c get Device.DHCPv4.ClientNumberOfEntries 2>/dev/null" | grep -q ' => ' && break; done
  $ R "obuspa -c get Device.DHCPv4.ClientNumberOfEntries"
  Device.DHCPv4.ClientNumberOfEntries => \d+ (re)
