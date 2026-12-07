Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

  $ R logger -t cram "Starting process started by procd verification tests"

This Helper methods gets process enabled by Procd and pid of the process \
provided, #Param1 - Name of the process or service:

  $ get_status_and_pid() { EnableStatus=$(R "ba-cli -j -l 'service.list()' | " \
  > "grep '^\\[' | jsonfilter -e '@[0][\"$1\"][\"instances\"][\"$1\"].running'"); \
  > echo "$1 $EnableStatus"; \
  > Pid=$(R "ba-cli -j -l 'service.list()' | grep '^\\[' | " \
  > "jsonfilter -e '@[0][\"$1\"][\"instances\"][\"$1\"].pid'"); echo "$1 $Pid";}

Ensure that all services migrated to procd are no longer using the obsolete amx_init_functions.sh-based init system, with the exception of non-migrated prplware components except Amx Shutdown:

  $ R "grep -r amx_init_functions.sh /etc/init.d" | grep -vE 'amx-shutdown-wait'
  [1]

Verify expected processes that should be started by procd are running, using \
ba-cli service.list() call, verify procd enabled true and pid:

  $ for process in tr181-dnssd tr181-upnp tr181-httpaccess tr181-syslog \
  > tr181-powerstatus; do get_status_and_pid $process; done
  tr181-dnssd 1
  tr181-dnssd \d+ (re)
  tr181-upnp 1
  tr181-upnp \d+ (re)
  tr181-httpaccess 1
  tr181-httpaccess \d+ (re)
  tr181-syslog 1
  tr181-syslog \d+ (re)
  tr181-powerstatus 1
  tr181-powerstatus \d+ (re)

  $ for process in tr181-security tr181-periodicfileupload tr181-bulkdata \
  > tr181-temperature deviceinfo-system tr181-usermanagement; \
  > do get_status_and_pid $process; done
  tr181-security 1
  tr181-security \d+ (re)
  tr181-periodicfileupload 1
  tr181-periodicfileupload \d+ (re)
  tr181-bulkdata 1
  tr181-bulkdata \d+ (re)
  tr181-temperature 1
  tr181-temperature \d+ (re)
  deviceinfo-system 1
  deviceinfo-system \d+ (re)
  tr181-usermanagement 1
  tr181-usermanagement \d+ (re)

  $ for process in tr181-ipdiagnostics tr181-dynamicdns tr181-mcastd tr181-led \
  > tr181-button tr181-captiveportal; do get_status_and_pid $process; done
  tr181-ipdiagnostics 1
  tr181-ipdiagnostics \d+ (re)
  tr181-dynamicdns 1
  tr181-dynamicdns \d+ (re)
  tr181-mcastd 1
  tr181-mcastd \d+ (re)
  tr181-led 1
  tr181-led \d+ (re)
  tr181-button 1
  tr181-button \d+ (re)
  tr181-captiveportal 1
  tr181-captiveportal \d+ (re)

  $ for process in tr181-mqttbroker tr181-dhcpv4client tr181-dhcpv6client \
  > tr181-sfp tr181-logical; do get_status_and_pid $process; done
  tr181-mqttbroker 1
  tr181-mqttbroker \d+ (re)
  tr181-dhcpv4client 1
  tr181-dhcpv4client \d+ (re)
  tr181-dhcpv6client 1
  tr181-dhcpv6client \d+ (re)
  tr181-sfp 1
  tr181-sfp \d+ (re)
  tr181-logical 1
  tr181-logical \d+ (re)

  $ for process in tr181-usb tr181-neighbordiscovery ethernet-manager \
  > tr181-routeradvertisement tr181-xpon; do get_status_and_pid $process; done
  tr181-usb 1
  tr181-usb \d+ (re)
  tr181-neighbordiscovery 1
  tr181-neighbordiscovery \d+ (re)
  ethernet-manager 1
  ethernet-manager \d+ (re)
  tr181-routeradvertisement 1
  tr181-routeradvertisement \d+ (re)
  tr181-xpon 1
  tr181-xpon \d+ (re)

  $ for process in tr181-dslite amx-processmonitor multisettings \
  > packet-interception oopsmonitor amx-faultmonitor; \
  > do get_status_and_pid $process; done
  tr181-dslite 1
  tr181-dslite \d+ (re)
  amx-processmonitor 1
  amx-processmonitor \d+ (re)
  multisettings 1
  multisettings \d+ (re)
  packet-interception 1
  packet-interception \d+ (re)
  oopsmonitor 1
  oopsmonitor \d+ (re)
  amx-faultmonitor 1
  amx-faultmonitor \d+ (re)

  $ for process in netmodel reboot-service tr181-pcp tr181-device tr181-mqtt; \
  > do get_status_and_pid $process; done
  netmodel 1
  netmodel \d+ (re)
  reboot-service 1
  reboot-service \d+ (re)
  tr181-pcp 1
  tr181-pcp \d+ (re)
  tr181-device 1
  tr181-device \d+ (re)
  tr181-mqtt 1
  tr181-mqtt \d+ (re)

  $ for process in tr181-firewall tr181-qos tr181-bridging tr181-ppp \
  > time-manager deviceinfo-manager; do get_status_and_pid $process; done
  tr181-firewall 1
  tr181-firewall \d+ (re)
  tr181-qos 1
  tr181-qos \d+ (re)
  tr181-bridging 1
  tr181-bridging \d+ (re)
  tr181-ppp 1
  tr181-ppp \d+ (re)
  time-manager 1
  time-manager \d+ (re)
  deviceinfo-manager 1
  deviceinfo-manager \d+ (re)

  $ for process in gmap-server  hosts-manager dhcpv4-manager \
  > ip-manager; do get_status_and_pid $process; done
  gmap-server 1
  gmap-server \d+ (re)
  hosts-manager 1
  hosts-manager \d+ (re)
  dhcpv4-manager 1
  dhcpv4-manager \d+ (re)
  ip-manager 1
  ip-manager \d+ (re)

  $ for process in routing-manager netdev-plugin pcm-manager dhcpv6s-manager; \
  > do get_status_and_pid $process; done
  routing-manager 1
  routing-manager \d+ (re)
  netdev-plugin 1
  netdev-plugin \d+ (re)
  pcm-manager 1
  pcm-manager \d+ (re)
  dhcpv6s-manager 1
  dhcpv6s-manager \d+ (re)

Verify pwhm process:

  $ EnableStatus=$(R "ba-cli -j -l 'service.list()' | grep '^\\[' | jsonfilter -e " \
  > "'@[0][\"prplmesh_whm\"][\"instances\"][\"wld\"].running'"); \
  > Pid=$(R "ba-cli -j -l 'service.list()' | grep '^\\[' | jsonfilter -e " \
  > "'@[0][\"prplmesh_whm\"][\"instances\"][\"wld\"].pid'");
  > echo "wld $EnableStatus"; echo "wld $Pid"
  wld 1
  wld \d+ (re)

Verify odhcpd process:

  $ EnableStatus=$(R "ba-cli -j -l 'service.list()' | grep '^\\[' | jsonfilter -e " \
  > "'@[0][\"odhcpd\"][\"instances\"][\"instance1\"].running'"); \
  > Pid=$(R "ba-cli -j -l 'service.list()' | grep '^\\[' | jsonfilter -e " \
  > "'@[0][\"odhcpd\"][\"instances\"][\"instance1\"].pid'");
  > echo "odhcpd $EnableStatus"; echo "odhcpd $Pid"
  odhcpd 1
  odhcpd \d+ (re)

  $ [ "${DUT_HAS_MODEM:-1}" = "1" ] || exit 80

  $ get_status_and_pid cellular-manager
  cellular-manager 1
  cellular-manager \d+ (re)