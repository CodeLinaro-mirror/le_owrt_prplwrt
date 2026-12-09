Create R alias and restart datacollect-agent:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ alias C="${CRAM_REMOTE_COPY:-}"

  $ R logger -t cram "Starting datacollect.t"

  $ R "/etc/init.d/datacollect-agent stop > /dev/null 2>&1; while pidof datacollect-agent > /dev/null; do sleep 1; done; /etc/init.d/datacollect-agent start"

  $ R "for i in \$(seq 1 30); do ba-cli -l 'DataCollect.Status?' 2>/dev/null | grep -q Enabled && exit 0; sleep 1; done; exit 1"

Check initial data model:

  $ R "ba-cli 'DataCollect.?' | grep -Ev '^(>|$)'"
  DataCollect.
  DataCollect.AhDSourceNumberOfEntries=0
  DataCollect.Enable=1
  DataCollect.Status="Enabled"

Add new AhDSource instance in data model:

  $ R "ba-cli 'DataCollect.AhDSource.+{Name=ahdsource,Alias=ahdsource}'" | sed '/^$/d' | tail -n +2
  DataCollect.AhDSource.1.
  DataCollect.AhDSource.1.Alias="ahdsource"

Cleanup data model instances:

  $ R "ba-cli 'DataCollect.AhDSource.ahdsource.-'" > /dev/null

Load a SystemProbe transfer in PeriodicFileTransfer, the defaults are only
loaded when there is no saved data model:

  $ C ${TESTDIR}/fixtures/datacollect/20_datacollect_test.odl root@${TARGET_LAN_IP}:/etc/amx/tr181-periodicfileupload/defaults.d/20_datacollect_test.odl 2>/dev/null

  $ R "/etc/init.d/tr181-periodicfileupload stop; while pidof tr181-periodicfileupload > /dev/null; do sleep 1; done; rm -f /etc/config/tr181-periodicfileupload/odl/*; /etc/init.d/tr181-periodicfileupload start"

  $ R "for i in \$(seq 1 30); do ba-cli -l 'PeriodicFileTransfer.Transfer.SYSTEM_PROBE_PERIODIC.Status?' 2>/dev/null | grep -q Idle && break; sleep 1; done"

  $ R "ba-cli -l 'PeriodicFileTransfer.TypesSupported?' | sed '/^$/d'"
  ProcessFaults,KernelFaults,SystemProbe

Simulate a file-based datacollect-collector, its config is read from the LCM
rootfs of the source given to registerAhDSource():

  $ R "mkdir -p /lcm/cthulhu/rootfs/cram-ahdsource/usr/lib/datacollect/config"

  $ C ${TESTDIR}/fixtures/datacollect/datacollect-config.cfg root@${TARGET_LAN_IP}:/lcm/cthulhu/rootfs/cram-ahdsource/usr/lib/datacollect/config/datacollect-config.cfg 2>/dev/null

  $ R "ba-cli 'DataCollect.registerAhDSource(source=cram-ahdsource)'" | sed '/^$/d' | tail -n +2
  DataCollect.registerAhDSource() returned
  [
      ""
  ]

  $ R "ba-cli 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.?' | sed '/^$/d'" | tail -n +2
  DataCollect.AhDSource.2.AhDCPfile.
  DataCollect.AhDSource.2.AhDCPfile.AutomaticStopsNumberOfEntries=0
  DataCollect.AhDSource.2.AhDCPfile.Enable=1
  DataCollect.AhDSource.2.AhDCPfile.Name=""
  DataCollect.AhDSource.2.AhDCPfile.Status="Enabled"
  DataCollect.AhDSource.2.AhDCPfile.Type="file-based"
  DataCollect.AhDSource.2.AhDCPfile.Config.
  DataCollect.AhDSource.2.AhDCPfile.Config.AutomaticRestartEnable=1
  DataCollect.AhDSource.2.AhDCPfile.Config.MaxFileSize=12
  DataCollect.AhDSource.2.AhDCPfile.Config.SendInterval=3600
  DataCollect.AhDSource.2.AhDCPfile.Config.WaitInterval=5
  DataCollect.AhDSource.2.AhDCPfile.FileTransfer.
  DataCollect.AhDSource.2.AhDCPfile.FileTransfer.MaxFileSizeTransferName="SYSTEM_PROBE_PERIODIC"
  DataCollect.AhDSource.2.AhDCPfile.FileTransfer.OnDemandTransferName=""
  DataCollect.AhDSource.2.AhDCPfile.FileTransfer.PeriodicTransferName="SYSTEM_PROBE_PERIODIC"
  DataCollect.AhDSource.2.AhDCPfile.Stats.
  DataCollect.AhDSource.2.AhDCPfile.Stats.CurrentFileSize=0
  DataCollect.AhDSource.2.AhDCPfile.Stats.NumberFilesSent=0

Write the first event, the collector writes the file and reports it to the agent:

  $ R "mkdir -p /tmp/datacollect; rm -f /tmp/datacollect/datacollect_file.txt"

  $ R "echo hello >> /tmp/datacollect/datacollect_file.txt"

  $ R "ba-cli 'DataCollect.logEvent(source=cram-ahdsource,message=hello,message_len=6,data_id=dataid1,cp_type=1)'" | sed '/^$/d' | tail -n +2
  DataCollect.logEvent() returned
  [
      ""
  ]

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Status?' | sed '/^$/d'"
  Enabled

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Stats.CurrentFileSize?' | sed '/^$/d'"
  6

Write the second event, MaxFileSize is reached so the AhDCPfile is stopped and
the PeriodicFileTransfer is triggered:

  $ R "echo hello >> /tmp/datacollect/datacollect_file.txt"

  $ R "ba-cli 'DataCollect.logEvent(source=cram-ahdsource,message=hello,message_len=6,data_id=dataid1,cp_type=1)'" | sed '/^$/d' | tail -n +2
  DataCollect.logEvent() returned
  [
      ""
  ]

  $ R "wc -c < /tmp/datacollect/datacollect_file.txt"
  12

  $ R "ba-cli 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.?' | sed '/^$/d'" | tail -n +2
  DataCollect.AhDSource.2.AhDCPfile.
  DataCollect.AhDSource.2.AhDCPfile.AutomaticStopsNumberOfEntries=1
  DataCollect.AhDSource.2.AhDCPfile.Enable=1
  DataCollect.AhDSource.2.AhDCPfile.Name=""
  DataCollect.AhDSource.2.AhDCPfile.Status="Stopped"
  DataCollect.AhDSource.2.AhDCPfile.Type="file-based"
  DataCollect.AhDSource.2.AhDCPfile.AutomaticStops.1.
  DataCollect.AhDSource.2.AhDCPfile.AutomaticStops.1.Indication="File max size reached"
  DataCollect.AhDSource.2.AhDCPfile.AutomaticStops.1.Timestamp="\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d.\d+Z" (re)
  DataCollect.AhDSource.2.AhDCPfile.Config.
  DataCollect.AhDSource.2.AhDCPfile.Config.AutomaticRestartEnable=1
  DataCollect.AhDSource.2.AhDCPfile.Config.MaxFileSize=12
  DataCollect.AhDSource.2.AhDCPfile.Config.SendInterval=3600
  DataCollect.AhDSource.2.AhDCPfile.Config.WaitInterval=5
  DataCollect.AhDSource.2.AhDCPfile.FileTransfer.
  DataCollect.AhDSource.2.AhDCPfile.FileTransfer.MaxFileSizeTransferName="SYSTEM_PROBE_PERIODIC"
  DataCollect.AhDSource.2.AhDCPfile.FileTransfer.OnDemandTransferName=""
  DataCollect.AhDSource.2.AhDCPfile.FileTransfer.PeriodicTransferName="SYSTEM_PROBE_PERIODIC"
  DataCollect.AhDSource.2.AhDCPfile.Stats.
  DataCollect.AhDSource.2.AhDCPfile.Stats.CurrentFileSize=0
  DataCollect.AhDSource.2.AhDCPfile.Stats.NumberFilesSent=0

Check the transfer was triggered in PeriodicFileTransfer, the upload fails as
the profile points to a local stub URL:

  $ sleep 2

  $ R "ba-cli 'PeriodicFileTransfer.Transfer.SYSTEM_PROBE_PERIODIC.?' | sed '/^$/d'" | tail -n +2 | grep -v NextTransferDate
  PeriodicFileTransfer.Transfer.4.
  PeriodicFileTransfer.Transfer.4.Alias="SYSTEM_PROBE_PERIODIC"
  PeriodicFileTransfer.Transfer.4.Enable=1
  PeriodicFileTransfer.Transfer.4.FileReference=""
  PeriodicFileTransfer.Transfer.4.Origin="System"
  PeriodicFileTransfer.Transfer.4.ProfileReference="PeriodicFileTransfer.Profile.2"
  PeriodicFileTransfer.Transfer.4.Status="Idle"
  PeriodicFileTransfer.Transfer.4.TimeReference="2025-06-20T04:00:00Z"
  PeriodicFileTransfer.Transfer.4.Type="SystemProbe"
  PeriodicFileTransfer.Transfer.4.UploadInterval=3600
  PeriodicFileTransfer.Transfer.4.X_PRPLWARE-COM_ForceTransfer=0
  PeriodicFileTransfer.Transfer.4.Stats.
  PeriodicFileTransfer.Transfer.4.Stats.FailedCount=1
  PeriodicFileTransfer.Transfer.4.Stats.LastErrorCode=9015
  PeriodicFileTransfer.Transfer.4.Stats.LastFailed="\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d.\d+Z" (re)
  PeriodicFileTransfer.Transfer.4.Stats.LastSuccess="1970-01-01T00:00:00Z"
  PeriodicFileTransfer.Transfer.4.Stats.SuccessCount=0

AhDCPfile is enabled again once WaitInterval is over:

  $ sleep 5

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Status?' | sed '/^$/d'"
  Enabled

Cleanup datacollect-collector simulation and restore PeriodicFileTransfer defaults:

  $ R "ba-cli 'DataCollect.AhDSource.cram-ahdsource.-'" > /dev/null

  $ R "rm -rf /lcm/cthulhu/rootfs/cram-ahdsource /tmp/datacollect/datacollect_file.txt"

  $ R "rm -f /etc/amx/tr181-periodicfileupload/defaults.d/20_datacollect_test.odl"

  $ R "/etc/init.d/tr181-periodicfileupload stop; while pidof tr181-periodicfileupload > /dev/null; do sleep 1; done; rm -f /etc/config/tr181-periodicfileupload/odl/*; /etc/init.d/tr181-periodicfileupload start"

  $ R "for i in \$(seq 1 30); do ba-cli -l 'PeriodicFileTransfer.TypesSupported?' 2>/dev/null | grep -q Faults && break; sleep 1; done"

  $ R "ba-cli -l 'PeriodicFileTransfer.TypesSupported?' | sed '/^$/d'"
  ProcessFaults,KernelFaults

  $ R logger -t cram "Finished datacollect tests ..."
