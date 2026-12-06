Verify the OSPv2 barometer after the generic fixture test restores the service.

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

  $ . "$TESTDIR/../lib/dm.sh"

  $ . "$TESTDIR/../lib/barometer.sh"

The I2C bus number can vary. Use the IIO child of the ICP-20100 bound at 0x63.

  $ R lsmod | grep -E '^icp20100[[:space:]]'
  icp20100\s.* (re)

  $ iio=$(barometer_find icp20100 0063 linear) && printf '%s\n' "$iio"
  /sys/bus/i2c/drivers/icp20100/[0-9]+-0063/iio:device[0-9]+ (re)

The driver exposes raw readings with scale and offset.

  $ R "test ! -e '$iio/in_pressure_input' && test ! -e '$iio/in_temp_input'"

Require plausible readings and a change in at least one channel. Allow several
samples because successive readings can quantize to the same value.

  $ barometer_check_live "$iio" linear
  [0-9]+([.][0-9]+)? [0-9]+([.][0-9]+)? (re)
  [0-9]+([.][0-9]+)? [0-9]+([.][0-9]+)? (re)

The plugin publishes pressure in Pa. Compare it with a fresh sysfs reading
using the default 30 Pa pressure accuracy as the tolerance.

  $ barometer=Device.X_PRPLWARE-COM_Barometer.Data

  $ barometer_wait "$barometer"
  Device.X_PRPLWARE-COM_Barometer.Data matched * (glob)

  $ entry=$(barometer_entry "$barometer") && printf '%s\n' "$entry"
  <senml [^>]*n="pressure"[^>]* u="Pa"[^>]* v="[0-9]+([.][0-9]+)?"[^>]*></senml> (re)

  $ barometer_check_pressure "$entry" "$iio" linear
  SenML [0-9]+([.][0-9]+)? Pa, sysfs [0-9]+([.][0-9]+)? kPa (re)

DeviceInfo publishes the barometer data in Location.2.

  $ location=Device.DeviceInfo.Location.2.DataObject

  $ barometer_wait "$location"
  Device.DeviceInfo.Location.2.DataObject matched * (glob)

  $ barometer_entry "$location"
  <senml [^>]*n="pressure"[^>]* u="Pa"[^>]* v="[0-9]+([.][0-9]+)?"[^>]*></senml> (re)
