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

With AutomaticRestartEnable=0 the AhDCPfile stays stopped once MaxFileSize is
reached, also after WaitInterval, and events are dropped while it is stopped:

  $ R "ba-cli 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Config.AutomaticRestartEnable=0'" > /dev/null

  $ R "ba-cli 'DataCollect.logEvent(source=cram-ahdsource,message=hello,message_len=6,data_id=dataid1,cp_type=1)'" > /dev/null
  $ R "ba-cli 'DataCollect.logEvent(source=cram-ahdsource,message=hello,message_len=6,data_id=dataid1,cp_type=1)'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Status?' | sed '/^$/d'"
  Stopped

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.AutomaticStopsNumberOfEntries?' | sed '/^$/d'"
  2

  $ sleep 6

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Status?' | sed '/^$/d'"
  Stopped

  $ R "ba-cli 'DataCollect.logEvent(source=cram-ahdsource,message=hello,message_len=6,data_id=dataid1,cp_type=1)'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Stats.CurrentFileSize?' | sed '/^$/d'"
  0

Enable the AhDCPfile again and restore AutomaticRestartEnable, events are
counted again:

  $ R "ba-cli 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Enable=0'" > /dev/null
  $ R "ba-cli 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Enable=1'" > /dev/null
  $ R "ba-cli 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Config.AutomaticRestartEnable=1'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Status?' | sed '/^$/d'"
  Enabled

  $ R "ba-cli 'DataCollect.logEvent(source=cram-ahdsource,message=hello,message_len=6,data_id=dataid1,cp_type=1)'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Stats.CurrentFileSize?' | sed '/^$/d'"
  6

A SendInterval change is propagated to the UploadInterval of the periodic
transfer named by FileTransfer.PeriodicTransferName:

  $ R "ba-cli -l 'PeriodicFileTransfer.Transfer.SYSTEM_PROBE_PERIODIC.UploadInterval?' | sed '/^$/d'"
  3600

  $ R "ba-cli 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Config.SendInterval=1800'" > /dev/null

  $ R "for i in \$(seq 1 5); do ba-cli -l 'PeriodicFileTransfer.Transfer.SYSTEM_PROBE_PERIODIC.UploadInterval?' | grep -q 1800 && break; sleep 1; done"

  $ R "ba-cli -l 'PeriodicFileTransfer.Transfer.SYSTEM_PROBE_PERIODIC.UploadInterval?' | sed '/^$/d'"
  1800

An UploadInterval change of that transfer is propagated back to SendInterval.
This also checks the agent still receives PeriodicFileTransfer events after
tr181-periodicfileupload was restarted, for an AhDSource that is not instance 1:

  $ R "ba-cli 'PeriodicFileTransfer.Transfer.SYSTEM_PROBE_PERIODIC.UploadInterval=900'" > /dev/null

  $ R "for i in \$(seq 1 5); do ba-cli -l 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Config.SendInterval?' | grep -q 900 && break; sleep 1; done"

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-ahdsource.AhDCPfile.Config.SendInterval?' | sed '/^$/d'"
  900

  $ R "ba-cli -l 'PeriodicFileTransfer.Transfer.SYSTEM_PROBE_PERIODIC.UploadInterval?' | sed '/^$/d'"
  900

  $ R "pidof datacollect-agent > /dev/null && echo running"
  running

Cleanup datacollect-collector simulation and restore PeriodicFileTransfer defaults:

  $ R "ba-cli 'DataCollect.AhDSource.cram-ahdsource.-'" > /dev/null

  $ R "rm -rf /lcm/cthulhu/rootfs/cram-ahdsource /tmp/datacollect/datacollect_file.txt"

  $ R "rm -f /etc/amx/tr181-periodicfileupload/defaults.d/20_datacollect_test.odl"

  $ R "/etc/init.d/tr181-periodicfileupload stop; while pidof tr181-periodicfileupload > /dev/null; do sleep 1; done; rm -f /etc/config/tr181-periodicfileupload/odl/*; /etc/init.d/tr181-periodicfileupload start"

  $ R "for i in \$(seq 1 30); do ba-cli -l 'PeriodicFileTransfer.TypesSupported?' 2>/dev/null | grep -q Faults && break; sleep 1; done"

  $ R "ba-cli -l 'PeriodicFileTransfer.TypesSupported?' | sed '/^$/d'"
  ProcessFaults,KernelFaults

Add the MQTT.Client used by the message-based AhDCP, its Alias is the AhDCP name
of the collector config and it connects to the local broker:

  $ R "ba-cli 'MQTT.Client.+{Alias=\"cram-mqtt\", BrokerAddress=\"127.0.0.1\", Enable=\"true\"}'" > /dev/null

  $ R "for i in \$(seq 1 30); do ba-cli -l 'MQTT.Client.cram-mqtt.Status?' 2>/dev/null | grep -q Connected && break; sleep 1; done"

  $ R "ba-cli -l 'MQTT.Client.cram-mqtt.Status?' | sed '/^$/d'"
  Connected

Simulate a message-based datacollect-collector:

  $ R "mkdir -p /lcm/cthulhu/rootfs/cram-msg-ahdsource/usr/lib/datacollect/config"

  $ C ${TESTDIR}/fixtures/datacollect/datacollect-config-mqtt.cfg root@${TARGET_LAN_IP}:/lcm/cthulhu/rootfs/cram-msg-ahdsource/usr/lib/datacollect/config/datacollect-config.cfg 2>/dev/null

  $ R "ba-cli 'DataCollect.registerAhDSource(source=cram-msg-ahdsource)'" | sed '/^$/d' | tail -n +2
  DataCollect.registerAhDSource() returned
  [
      ""
  ]

  $ R "ba-cli 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.?' | sed '/^$/d'" | tail -n +2 | grep -v 'Stats\.Per'
  DataCollect.AhDSource.3.AhDCPmessage.
  DataCollect.AhDSource.3.AhDCPmessage.AutomaticStopsNumberOfEntries=0
  DataCollect.AhDSource.3.AhDCPmessage.Enable=1
  DataCollect.AhDSource.3.AhDCPmessage.Name="cram-mqtt"
  DataCollect.AhDSource.3.AhDCPmessage.Status="Enabled"
  DataCollect.AhDSource.3.AhDCPmessage.Type="message-based"
  DataCollect.AhDSource.3.AhDCPmessage.Config.
  DataCollect.AhDSource.3.AhDCPmessage.Config.AutomaticRestartEnable=1
  DataCollect.AhDSource.3.AhDCPmessage.Config.MaxAllowedBytesPerDay=1000000
  DataCollect.AhDSource.3.AhDCPmessage.Config.MaxAllowedBytesPerHour=100000
  DataCollect.AhDSource.3.AhDCPmessage.Config.MaxAllowedBytesPerMinute=10000
  DataCollect.AhDSource.3.AhDCPmessage.Config.MaxAllowedBytesPerSecond=1000
  DataCollect.AhDSource.3.AhDCPmessage.MQTT.
  DataCollect.AhDSource.3.AhDCPmessage.MQTT.BaseTopic="service/cram"
  DataCollect.AhDSource.3.AhDCPmessage.MQTT.GroupTopic="datacollect"
  DataCollect.AhDSource.3.AhDCPmessage.MQTT.TypeTopic="event"
  DataCollect.AhDSource.3.AhDCPmessage.Stats.

Subscribe to the AhDCPmessage topics on the local broker, then send a message
with logEvent() and cp_type=0, the agent publishes it with MQTT.Client.cram-mqtt
on <BaseTopic>/<GroupTopic>/<SerialNumber>/<random>/<TypeTopic>/<DATAID>:

  $ R "rm -f /tmp/datacollect_mqtt; mosquitto_sub -C 1 -W 15 -v -t 'service/cram/#' > /tmp/datacollect_mqtt 2>&1 &"

  $ sleep 1

  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=hello,message_len=5,data_id=dataid1,cp_type=0)'" | sed '/^$/d' | tail -n +2
  DataCollect.logEvent() returned
  [
      ""
  ]

  $ R "for i in \$(seq 1 15); do [ -s /tmp/datacollect_mqtt ] && break; sleep 1; done; cat /tmp/datacollect_mqtt"
  service/cram/datacollect/\S+/\d+/event/DATAID1 hello (re)

Check the message is counted in the ongoing PerHourTS and PerDayTS time slots:

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Stats.PerHourTS.1.BytesSent?' | sed '/^$/d'"
  5

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Stats.PerHourTS.1.MessagesSent?' | sed '/^$/d'"
  1

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Stats.PerDayTS.1.BytesSent?' | sed '/^$/d'"
  5

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Stats.PerDayTS.1.MessagesSent?' | sed '/^$/d'"
  1

msgs prints the number of messages counted today for an AhDSource:

  $ msgs() { ${CRAM_REMOTE_COMMAND:-} "ba-cli -l 'DataCollect.AhDSource.$1.AhDCPmessage.Stats.PerDayTS.1.MessagesSent?' | sed '/^\$/d'"; }

Exceed MaxAllowedBytesPerSecond, logEvent() trusts message_len so a short
message reported as 1000 bytes reaches the 1000 bytes per second limit. The
event is dropped, the AhDCPmessage is stopped and an AutomaticStops entry is
added:

  $ sleep 1

  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=big,message_len=1000,data_id=dataid1,cp_type=0)'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Status?' | sed '/^$/d'"
  Stopped

  $ R "ba-cli 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.AutomaticStops.?' | sed '/^$/d'" | tail -n +2
  DataCollect.AhDSource.3.AhDCPmessage.AutomaticStops.1.
  DataCollect.AhDSource.3.AhDCPmessage.AutomaticStops.1.Indication="Max bytes per second reached"
  DataCollect.AhDSource.3.AhDCPmessage.AutomaticStops.1.Timestamp="\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d.\d+Z" (re)

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Stats.PerDayTS.1.BytesSent?' | sed '/^$/d'"
  5

With AutomaticRestartEnable=1 the AhDCPmessage is enabled again at the next second:

  $ R "for i in \$(seq 1 5); do ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Status?' | grep -q Enabled && break; sleep 1; done"

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Status?' | sed '/^$/d'"
  Enabled

With AutomaticRestartEnable=0 set in the data model, the AhDCPmessage stays
stopped once the limit is reached, and messages are dropped while it is stopped:

  $ R "ba-cli 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Config.AutomaticRestartEnable=0'" > /dev/null

  $ R "rm -f /tmp/datacollect_mqtt; mosquitto_sub -W 60 -v -t 'service/cram/#' > /tmp/datacollect_mqtt 2>&1 & echo \$! > /tmp/datacollect_mqtt.pid"

  $ sleep 1

  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=big,message_len=1000,data_id=dataid1,cp_type=0)'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Status?' | sed '/^$/d'"
  Stopped

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.AutomaticStopsNumberOfEntries?' | sed '/^$/d'"
  2

  $ sleep 3

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Status?' | sed '/^$/d'"
  Stopped

  $ before=$(msgs cram-msg-ahdsource)
  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=whilestopped,message_len=12,data_id=dataid1,cp_type=0)'" > /dev/null
  $ echo $(( $(msgs cram-msg-ahdsource) - before ))
  0

Enable the AhDCPmessage again and restore AutomaticRestartEnable, messages are
counted and published again:

  $ R "ba-cli 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Enable=0'" > /dev/null
  $ R "ba-cli 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Enable=1'" > /dev/null
  $ R "ba-cli 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Config.AutomaticRestartEnable=1'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.AhDCPmessage.Status?' | sed '/^$/d'"
  Enabled

  $ before=$(msgs cram-msg-ahdsource)
  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=reenabled,message_len=9,data_id=dataid1,cp_type=0)'" > /dev/null
  $ echo $(( $(msgs cram-msg-ahdsource) - before ))
  1

  $ sleep 1

  $ R "kill \$(cat /tmp/datacollect_mqtt.pid); rm -f /tmp/datacollect_mqtt.pid"

  $ R "grep -o 'DATAID1 [a-z]*$' /tmp/datacollect_mqtt"
  DATAID1 reenabled

With AutomaticRestartEnable=false in the collector config, the AhDCPmessage
stays stopped once the limit is reached:

  $ R "mkdir -p /lcm/cthulhu/rootfs/cram-norestart/usr/lib/datacollect/config"

  $ C ${TESTDIR}/fixtures/datacollect/datacollect-config-norestart.cfg root@${TARGET_LAN_IP}:/lcm/cthulhu/rootfs/cram-norestart/usr/lib/datacollect/config/datacollect-config.cfg 2>/dev/null

  $ R "ba-cli 'DataCollect.registerAhDSource(source=cram-norestart)'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-norestart.AhDCPmessage.Config.AutomaticRestartEnable?' | sed '/^$/d'"
  0

  $ R "ba-cli 'DataCollect.logEvent(source=cram-norestart,message=big,message_len=1000,data_id=dataid1,cp_type=0)'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-norestart.AhDCPmessage.Status?' | sed '/^$/d'"
  Stopped

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-norestart.AhDCPmessage.AutomaticStopsNumberOfEntries?' | sed '/^$/d'"
  1

  $ sleep 3

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-norestart.AhDCPmessage.Status?' | sed '/^$/d'"
  Stopped

  $ R "ba-cli 'DataCollect.AhDSource.cram-norestart.-'" > /dev/null

  $ R "rm -rf /lcm/cthulhu/rootfs/cram-norestart"

Exceed DataID.MaxNumberPerInterval, dataid2 allows 2 events per 5 seconds. The
third event stops the DataID and its events are dropped:

  $ R "rm -f /tmp/datacollect_mqtt; mosquitto_sub -W 60 -v -t 'service/cram/#' > /tmp/datacollect_mqtt 2>&1 & echo \$! > /tmp/datacollect_mqtt.pid"

  $ sleep 1

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.DataID.dataid2.Status?' | sed '/^$/d'"
  Enabled

  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=dataid2a,message_len=8,data_id=dataid2,cp_type=0)'" > /dev/null
  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=dataid2b,message_len=8,data_id=dataid2,cp_type=0)'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.DataID.dataid2.Status?' | sed '/^$/d'"
  Enabled

  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=dataid2c,message_len=8,data_id=dataid2,cp_type=0)'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.DataID.dataid2.Status?' | sed '/^$/d'"
  Stopped

  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=dataid2stopped,message_len=14,data_id=dataid2,cp_type=0)'" > /dev/null

An event for a DataID with Enable=0 is dropped:

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.DataID.dataid3.Status?' | sed '/^$/d'"
  Disabled

  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=dataid3a,message_len=8,data_id=dataid3,cp_type=0)'" > /dev/null

Check the published messages, the first two dataid2 events are published while
the third one, the stopped dataid2 event and the disabled dataid3 event are not:

  $ sleep 1

  $ R "kill \$(cat /tmp/datacollect_mqtt.pid); rm -f /tmp/datacollect_mqtt.pid"

  $ R "grep -o 'DATAID[0-9] [a-z0-9]*$' /tmp/datacollect_mqtt"
  DATAID2 dataid2a
  DATAID2 dataid2b

dataid2 is enabled again once its Interval is over:

  $ R "for i in \$(seq 1 10); do ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.DataID.dataid2.Status?' | grep -q Enabled && break; sleep 1; done"

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.DataID.dataid2.Status?' | sed '/^$/d'"
  Enabled

Disable and enable again the AhDSource and DataCollect, check logEvent() is not
counted in the AhDCPmessage Stats nor published while disabled:

  $ R "rm -f /tmp/datacollect_mqtt; mosquitto_sub -W 60 -v -t 'service/cram/#' > /tmp/datacollect_mqtt 2>&1 & echo \$! > /tmp/datacollect_mqtt.pid"

  $ sleep 1

  $ R "ba-cli 'DataCollect.AhDSource.cram-msg-ahdsource.Enable=0'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.Status?' | sed '/^$/d'"
  Disabled

  $ before=$(msgs cram-msg-ahdsource)
  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=ahdsourceoff,message_len=12,data_id=dataid1,cp_type=0)'" > /dev/null
  $ echo $(( $(msgs cram-msg-ahdsource) - before ))
  0

  $ R "ba-cli 'DataCollect.AhDSource.cram-msg-ahdsource.Enable=1'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-msg-ahdsource.Status?' | sed '/^$/d'"
  Enabled

  $ before=$(msgs cram-msg-ahdsource)
  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=ahdsourceon,message_len=11,data_id=dataid1,cp_type=0)'" > /dev/null
  $ echo $(( $(msgs cram-msg-ahdsource) - before ))
  1

  $ R "ba-cli 'DataCollect.Enable=0'" > /dev/null

  $ R "ba-cli -l 'DataCollect.Status?' | sed '/^$/d'"
  Disabled

  $ before=$(msgs cram-msg-ahdsource)
  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=datacollectoff,message_len=14,data_id=dataid1,cp_type=0)'" > /dev/null
  $ echo $(( $(msgs cram-msg-ahdsource) - before ))
  0

  $ R "ba-cli 'DataCollect.Enable=1'" > /dev/null

  $ R "ba-cli -l 'DataCollect.Status?' | sed '/^$/d'"
  Enabled

  $ before=$(msgs cram-msg-ahdsource)
  $ R "ba-cli 'DataCollect.logEvent(source=cram-msg-ahdsource,message=datacollecton,message_len=13,data_id=dataid1,cp_type=0)'" > /dev/null
  $ echo $(( $(msgs cram-msg-ahdsource) - before ))
  1

  $ sleep 1

  $ R "kill \$(cat /tmp/datacollect_mqtt.pid); rm -f /tmp/datacollect_mqtt.pid"

  $ R "grep -o 'DATAID1 [a-z]*$' /tmp/datacollect_mqtt"
  DATAID1 ahdsourceon
  DATAID1 datacollecton

Cleanup message-based datacollect-collector simulation:

  $ R "ba-cli 'DataCollect.Enable=1'" > /dev/null

  $ R "ba-cli 'DataCollect.AhDSource.cram-msg-ahdsource.-'" > /dev/null

  $ R "ba-cli 'MQTT.Client.cram-mqtt.-'" > /dev/null

  $ R "rm -rf /lcm/cthulhu/rootfs/cram-msg-ahdsource /tmp/datacollect_mqtt /tmp/datacollect_mqtt.pid"

registerAhDSource() and logEvent() are %protected, but libdatacollect connects
to the bus with public access (AMXB_PUBLIC), over USP when a collector runs in
an LCM container, else over ubus. On ubus the access level is not applied to
RPC calls, so both RPCs are accepted from a public connection, and from a plain
ubus call which has no access level at all:

  $ R "mkdir -p /lcm/cthulhu/rootfs/cram-public/usr/lib/datacollect/config"

  $ C ${TESTDIR}/fixtures/datacollect/datacollect-config-public.cfg root@${TARGET_LAN_IP}:/lcm/cthulhu/rootfs/cram-public/usr/lib/datacollect/config/datacollect-config.cfg 2>/dev/null

  $ R "ba-cli 'public; DataCollect.registerAhDSource(source=cram-public)'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.*.Name?'" | grep -c cram-public
  1

  $ R "ba-cli 'public; DataCollect.logEvent(source=cram-public,message=hello,message_len=6,data_id=dataid1,cp_type=1)'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.cram-public.AhDCPfile.Stats.CurrentFileSize?' | sed '/^$/d'"
  6

  $ R "ba-cli 'DataCollect.AhDSource.cram-public.-'" > /dev/null

  $ R "ubus call DataCollect registerAhDSource '{\"source\":\"cram-public\"}'" > /dev/null

  $ R "ba-cli -l 'DataCollect.AhDSource.*.Name?'" | grep -c cram-public
  1

  $ R "ba-cli 'DataCollect.AhDSource.cram-public.-'" > /dev/null

  $ R "rm -rf /lcm/cthulhu/rootfs/cram-public"

The source given to registerAhDSource() is the name of an LCM container, its
collector config is read from /lcm/cthulhu/rootfs/<source>/. A source that is
not a plain container name, or a config that resolves outside the container
root filesystem, is rejected and no AhDSource is created. It checks no
AhDSource was created from the cram-rejected config. sources_from_cfg counts
the AhDSources created from that config (0: rejected, 1: accepted):

  $ sources_from_cfg() { ${CRAM_REMOTE_COMMAND:-} "ba-cli -l 'DataCollect.AhDSource.*.Name?'" | grep -c cram-rejected; }

  $ cfg=usr/lib/datacollect/config/datacollect-config.cfg

Place the config where each invalid source would read it from:

  $ R "mkdir -p /tmp/cram-traversal/usr/lib/datacollect/config /lcm/cthulhu/rootfs/cram.rejected/usr/lib/datacollect/config /lcm/cthulhu/rootfs/cram/rejected/usr/lib/datacollect/config /lcm/cthulhu/rootfs/cram-victim/usr/lib/datacollect/config /lcm/cthulhu/rootfs/cram-thief/usr/lib/datacollect/config"

  $ for dst in /tmp/cram-traversal /lcm/cthulhu/rootfs/cram.rejected /lcm/cthulhu/rootfs/cram/rejected /lcm/cthulhu/rootfs/cram-victim; do C ${TESTDIR}/fixtures/datacollect/datacollect-config-rejected.cfg root@${TARGET_LAN_IP}:$dst/$cfg 2>/dev/null; done

  $ R "ln -s /lcm/cthulhu/rootfs/cram-victim/$cfg /lcm/cthulhu/rootfs/cram-thief/$cfg"

A source going up the directory tree is rejected:

  $ R "ba-cli 'DataCollect.registerAhDSource(source=\"../../..\")'" > /dev/null
  $ sources_from_cfg
  0
  [1]

  $ R "ba-cli 'DataCollect.registerAhDSource(source=\"../../../tmp/cram-traversal\")'" > /dev/null
  $ sources_from_cfg
  0
  [1]

A source with a '.' or a '/' is rejected:

  $ R "ba-cli 'DataCollect.registerAhDSource(source=\"cram.rejected\")'" > /dev/null
  $ sources_from_cfg
  0
  [1]

  $ R "ba-cli 'DataCollect.registerAhDSource(source=\"cram/rejected\")'" > /dev/null
  $ sources_from_cfg
  0
  [1]

A container whose config is a link to the config of another container is rejected:

  $ R "ba-cli 'DataCollect.registerAhDSource(source=cram-thief)'" > /dev/null
  $ sources_from_cfg
  0
  [1]

The same config is accepted from the container that owns it, one AhDSource
is created from it:

  $ R "ba-cli 'DataCollect.registerAhDSource(source=cram-victim)'" > /dev/null
  $ sources_from_cfg
  1

Cleanup source name tests:

  $ R "ba-cli 'DataCollect.AhDSource.cram-rejected.-'" > /dev/null

  $ R "rm -rf /tmp/cram-traversal \
  >   /lcm/cthulhu/rootfs/cram.rejected \
  >   /lcm/cthulhu/rootfs/cram \
  >   /lcm/cthulhu/rootfs/cram-victim \
  >   /lcm/cthulhu/rootfs/cram-thief"

Check nothing of the source name tests is left on the device:

  $ sources_from_cfg
  0
  [1]

  $ R "for d in /tmp/cram-traversal /lcm/cthulhu/rootfs/cram.rejected /lcm/cthulhu/rootfs/cram /lcm/cthulhu/rootfs/cram-victim /lcm/cthulhu/rootfs/cram-thief; do [ -e \$d ] && echo \$d; done; true"

  $ R logger -t cram "Finished datacollect tests ..."
