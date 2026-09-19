Location DeviceInfo Data Model tests

Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

  $ R logger -t cram Starting $TESTFILE

Verify deviceinfo-manager is running:

  $ R "pgrep -f deviceinfo-manager"
  [0-9]+ (re)

Verify exactly two Location instances exist by default:

  $ R logger -t cram "Test Device.DeviceInfo. DM"

  $ R "ba-cli 'Device.DeviceInfo.Location.?' | grep -E '^Device\\.DeviceInfo\\.Location\\.[0-9]+\\.$' | wc -l"
  2

  $ R logger -t cram "Verify GPS and Barometer Source"

Verify GPS location source:

  $ R "ba-cli 'Device.DeviceInfo.Location.1.Source?'" | grep -Ev '^>|^$'
  Device.DeviceInfo.Location.1.Source="GPS"

Verify Barometer location source:

  $ R "ba-cli 'Device.DeviceInfo.Location.2.Source?'" | grep -Ev '^>|^$'
  Device.DeviceInfo.Location.2.Source="Barometer"

  $ R "ba-cli Device.DeviceInfo.Location.1.ExternalProtocol=\"CWMP\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.1.ExternalProtocol failed (15 - is read only)

  $ R "ba-cli Device.DeviceInfo.Location.1.ExternalSource=\"https://192.168.1.10/acs\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.1.ExternalSource failed (15 - is read only)

  $ R "ba-cli Device.DeviceInfo.Location.1.Source=\"External\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.1.Source failed (15 - is read only)

  $ R "ba-cli Device.DeviceInfo.Location.1.AcquiredTime=\"2026-09-17T19:32:17Z\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.1.AcquiredTime failed (15 - is read only)

  $ R logger -t cram "Verify GPS and Barometer DataObject cannot be overwritten"

  $ R "ba-cli Device.DeviceInfo.Location.1.DataObject=\"gps-data\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.1.DataObject failed (15 - is read only)

  $ R "ba-cli Device.DeviceInfo.Location.2.DataObject=\"baro-data\"" 2>&1 | grep "is read only"
  ERROR: set Device.DeviceInfo.Location.2.DataObject failed (15 - is read only)

  $ R logger -t cram "Verify a new instance created has Source=External, ExternalProtocol=USP and a unique identifier for ExternalSource"

Add a Location instance and keep the index that ba-cli prints. Adding an
object does not guarantee the next index (indexes of deleted instances are
not reused, and the DUT may already have extra instances), so the test
must not assume Location.3:

  $ R logger -t cram "Create new location instance"
  $ loc_idx=$(R "ba-cli Device.DeviceInfo.Location.+" | sed -n 's/.*Device\.DeviceInfo\.Location\.\([0-9][0-9]*\)\..*/\1/p' | tail -1)
  $ echo "location=${loc_idx}"
  location=[0-9]+ (re)

  $ R "ba-cli 'Device.DeviceInfo.Location.?' | grep -E '^Device\\.DeviceInfo\\.Location\\.[0-9]+\\.$' | wc -l"
  3

  $ R logger -t cram "Verify default values of newly created location instance"

  $ R "ba-cli 'Device.DeviceInfo.Location.${loc_idx}.Source?'" | grep -Ev '^>|^$'
  Device\.DeviceInfo\.Location\.[0-9]+\.Source="External" (re)

  $ R "ba-cli 'Device.DeviceInfo.Location.${loc_idx}.ExternalSource?'" | grep -Ev '^>|^$'
  Device\.DeviceInfo\.Location\.[0-9]+\.ExternalSource="cpe-[0-9]+" (re)

  $ R "ba-cli 'Device.DeviceInfo.Location.${loc_idx}.ExternalProtocol?'" | grep -Ev '^>|^$'
  Device\.DeviceInfo\.Location\.[0-9]+\.ExternalProtocol="USP" (re)

  $ R logger -t cram "Delete newly created location instance"

  $ R "ba-cli Device.DeviceInfo.Location.${loc_idx}- | tail -n 1"
  Device\.DeviceInfo\.Location\.[0-9]+\. (re)

Verify the added instance is gone:

  $ R "ba-cli 'Device.DeviceInfo.Location.?'" | grep -c "^Device\.DeviceInfo\.Location\.${loc_idx}\.$" || true
  0

  $ R "ba-cli 'Device.DeviceInfo.Location.?' | grep -E '^Device\\.DeviceInfo\\.Location\\.[0-9]+\\.$' | wc -l"
  2

  $ R logger -t cram "$TESTFILE finished!"
