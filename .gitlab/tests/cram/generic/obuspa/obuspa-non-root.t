Set up the remote command:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check that obuspa runs as user and group obuspa:

  $ R "stat -c '%U:%G' /proc/\$(pidof obuspa)"
  obuspa:obuspa

Check that obuspa is a member of the certificates group, to read the device private key:

  $ R "id -Gn obuspa | tr ' ' '\n' | sort"
  certificates
  obuspa

Check that obuspa has no capabilities:

  $ R "grep -E '^Cap(Prm|Eff|Amb):' /proc/\$(pidof obuspa)/status | tr -s '\t' ' '"
  CapPrm: 0000000000000000
  CapEff: 0000000000000000
  CapAmb: 0000000000000000

Check the ownership of the obuspa database and of the USP Broker sockets:

  $ R "stat -c '%a %U:%G %n' /etc/obuspa /etc/obuspa/obuspa.db /var/run/usp /var/run/usp/broker_controller_path /var/run/usp/broker_agent_path"
  700 obuspa:obuspa /etc/obuspa
  \d+ obuspa:obuspa /etc/obuspa/obuspa.db (re)
  755 obuspa:obuspa /var/run/usp
  777 obuspa:obuspa /var/run/usp/broker_controller_path
  777 obuspa:obuspa /var/run/usp/broker_agent_path

  $ R "test -e /etc/obuspa.db"
  [1]

Check that the USP Broker serves the data model of a USP Service:

  $ R "obuspa -c get Device.DeviceInfo.SoftwareVersion"
  Device.DeviceInfo.SoftwareVersion => .+ (re)

Check that a value set in the obuspa database is kept across an obuspa restart:

  $ ALIAS=$(R "obuspa -c get Device.LocalAgent.Controller.1.Alias | sed -n 's/^.* => //p'")
  $ R "obuspa -c set Device.LocalAgent.Controller.1.Alias cram-non-root" > /dev/null
  $ R "/etc/init.d/obuspa restart"; sleep 10
  $ R "obuspa -c get Device.LocalAgent.Controller.1.Alias"
  Device.LocalAgent.Controller.1.Alias => cram-non-root
  $ R "obuspa -c set Device.LocalAgent.Controller.1.Alias ${ALIAS}" > /dev/null
