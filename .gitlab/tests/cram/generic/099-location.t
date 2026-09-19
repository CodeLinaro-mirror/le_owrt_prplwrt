Location DeviceInfo Data Model tests

Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Verify deviceinfo-manager is running:

  $ R "pgrep -f deviceinfo-manager"
  [0-9]+ (re)

Verify exactly two Location instances exist by default:

  $ R logger -t cram "Test Device.DeviceInfo. DM"

  $ R "ubus-cli 'Device.DeviceInfo.Location.?' | grep -E '^Device\\.DeviceInfo\\.Location\\.[0-9]+\\.$' | wc -l"
  2

  $ R logger -t cram "Verify GPS and Barometer Source"

Verify GPS location source:

  $ R "ubus-cli 'Device.DeviceInfo.Location.1.Source?'" | grep -Ev '^>|^$'
  Device.DeviceInfo.Location.1.Source="GPS"

Verify Barometer location source:

  $ R "ubus-cli 'Device.DeviceInfo.Location.2.Source?'" | grep -Ev '^>|^$'
  Device.DeviceInfo.Location.2.Source="Barometer"

  $ R "ubus-cli Device.DeviceInfo.Location.1.ExternalProtocol=\"CWMP\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.1.ExternalProtocol failed (15 - is read only)

  $ R "ubus-cli Device.DeviceInfo.Location.1.ExternalSource=\"https://192.168.1.10/acs\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.1.ExternalSource failed (15 - is read only)

  $ R "ubus-cli Device.DeviceInfo.Location.1.Source=\"External\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.1.Source failed (15 - is read only)

  $ R "ubus-cli Device.DeviceInfo.Location.1.AcquiredTime=\"2026-09-17T19:32:17Z\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.1.AcquiredTime failed (15 - is read only)

  $ R logger -t cram "Verify GPS and Barometer DataObject cannot be overwritten"

  $ R "ubus-cli Device.DeviceInfo.Location.1.DataObject=\"gps-data\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.1.DataObject failed (15 - is read only)

  $ R "ubus-cli Device.DeviceInfo.Location.2.DataObject=\"baro-data\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.2.DataObject failed (15 - is read only)

  $ R logger -t cram "Verify a new instance created has Source=External, ExternalProtocol=USP and a unique identifier for ExternalSource"

  $ R "ubus-cli Device.DeviceInfo.Location.+ | tail -n 1"
  Device.DeviceInfo.Location.3.

  $ R "ubus-cli 'Device.DeviceInfo.Location.?' | grep -E '^Device\\.DeviceInfo\\.Location\\.[0-9]+\\.$' | wc -l"
  3

  $ R "ubus-cli 'Device.DeviceInfo.Location.3.Source?'" | grep -Ev '^>|^$'
  Device.DeviceInfo.Location.3.Source="External"

  $ R "ubus-cli 'Device.DeviceInfo.Location.3.ExternalSource?'" | grep -Ev '^>|^$'
  Device.DeviceInfo.Location.3.ExternalSource="cpe-3"

  $ R "ubus-cli 'Device.DeviceInfo.Location.3.ExternalProtocol?'" | grep -Ev '^>|^$'
  Device.DeviceInfo.Location.3.ExternalProtocol="USP"

  $ R "ubus-cli Device.DeviceInfo.Location.3- | tail -n 1"
  Device.DeviceInfo.Location.3.

  $ R "ubus-cli 'Device.DeviceInfo.Location.?' | grep -E '^Device\\.DeviceInfo\\.Location\\.[0-9]+\\.$' | wc -l"
  2
