tr181-barometer data path: fake IIO device and verify the Barometer data model

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ R logger -t cram "Starting $TESTFILE"
  $ . "$TESTDIR/../lib/dm.sh"
  $ . "$TESTDIR/../lib/sensors.sh"

Create the fake sensor and restart the plugin, even if it was not running.

  $ R logger -t cram "Test tr181-barometer with a dummy pressure sensor path"

  $ baro_fixture_start 91.392109375 15000
  barometer fixture started

  $ baro_fixture_path_check
  BAROMETER_IIO_PATH=/tmp/iio
  barometer fixture path exported

Wait for the plugin to register its DM and publish the fixture pressure.

  $ dm_wait_for_value Device.X_PRPLWARE-COM_Barometer.Data '91392[.]1094'
  Device.X_PRPLWARE-COM_Barometer.Data matched /91392[.]1094/ after * (glob)

Confirm the actual plugin process is running.

  $ R "pgrep -x tr181-barometer"
  [0-9]+ (re)

  $ R "/etc/init.d/deviceinfo-manager restart >/dev/null 2>&1 && echo restarted deviceinfo-manager"
  restarted deviceinfo-manager

  $ dm_wait_for_value Device.X_PRPLWARE-COM_Barometer.Data '91392.1094'
  Device.X_PRPLWARE-COM_Barometer.Data matched /91392.1094/ after * (glob)

  $ dm_decoded_value Device.X_PRPLWARE-COM_Barometer.Data | senml_entry pressure
  <senml bt="*" n="pressure" u="Pa" v="91392.1094"></senml> (glob)

  $ dm_decoded_value Device.X_PRPLWARE-COM_Barometer.Data | senml_entry barometricHeight
  <senml n="barometricHeight" u="m" v="861.7078"></senml> (glob)

  $ dm_decoded_value Device.X_PRPLWARE-COM_Barometer.Data | senml_entry verticalUncertainty
  <senml n="verticalUncertainty" u="m" v="3.5000"></senml> (glob)

  $ dm_decoded_value Device.X_PRPLWARE-COM_Barometer.Data | senml_entry heightType
  <senml n="heightType" vs="AMSL"></senml>

  $ sleep 3

  $ R logger -t cram "Check if current Barometric data is updated in DeviceInfo.Location.2."
  $ dm_wait_for_value Device.DeviceInfo.Location.2.DataObject '91392.1094'
  Device.DeviceInfo.Location.2.DataObject matched /91392.1094/ after * (glob)

  $ test "$(dm_decoded_value Device.X_PRPLWARE-COM_Barometer.Data | senml_value pressure)" = "$(dm_decoded_value Device.DeviceInfo.Location.2.DataObject | senml_value pressure)" && echo "Barometer pressure matches DeviceInfo.Location.2"
  Barometer pressure matches DeviceInfo.Location.2

  $ test "$(dm_decoded_value Device.X_PRPLWARE-COM_Barometer.Data | senml_value verticalUncertainty)" = "$(dm_decoded_value Device.DeviceInfo.Location.2.DataObject | senml_value verticalUncertainty)" && echo "Barometer vertical uncertainty matches DeviceInfo.Location.2"
  Barometer vertical uncertainty matches DeviceInfo.Location.2

  $ baro_fixture_stop
  barometer fixture stopped

  $ R logger -t cram "$TESTFILE finished!"
