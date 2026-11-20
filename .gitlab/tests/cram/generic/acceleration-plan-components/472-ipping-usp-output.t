Check the output arguments of the IPPing() OperationComplete notification.
They must be the expected named outputs, with no extra arguments such as _retval:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ alias C="${CRAM_REMOTE_COPY:-scp}"
  $ remote_tool=$(R "mktemp /tmp/cram-usp.XXXXXX")
  $ trap 'R "rm -f \"$remote_tool\""' EXIT
  $ C "$TESTDIR/../../scripts/target/usp.lua" "root@${TARGET_LAN_IP}:$remote_tool" 2>/dev/null

Run one IPv4 ping against loopback and wait at most 30 s for OperationComplete:

  $ R "lua '$remote_tool' operate --timeout 30 Device.IP.Diagnostics. IPPing Host=127.0.0.1 ProtocolVersion=IPv4 NumberOfRepetitions=1 Timeout=1000 DataBlockSize=56"
  AverageResponseTime=[0-9]+ (re)
  AverageResponseTimeDetailed=[0-9]+ (re)
  FailureCount=0
  IPAddressUsed=127.0.0.1
  MaximumResponseTime=[0-9]+ (re)
  MaximumResponseTimeDetailed=[0-9]+ (re)
  MinimumResponseTime=[0-9]+ (re)
  MinimumResponseTimeDetailed=[0-9]+ (re)
  Status=Complete
  SuccessCount=1
