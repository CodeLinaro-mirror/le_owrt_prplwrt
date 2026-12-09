Create R alias and restart datacollect-agent:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

  $ R logger -t cram "Starting datacollect.t"

  $ R "/etc/init.d/datacollect-agent restart"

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

  $ R logger -t cram "Finished datacollect tests ..."
