Verify the Freedom barometer after the generic fixture test restores the service.

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

  $ . "$TESTDIR/../lib/dm.sh"

  $ . "$TESTDIR/../lib/barometer.sh"

The I2C bus number can vary. Use the IIO child of the BMP580 bound at 0x46.

  $ iio=$(barometer_find bmp280 0046 processed) && printf '%s\n' "$iio"
  /sys/bus/i2c/drivers/bmp280/[0-9]+-0046/iio:device[0-9]+ (re)

Require plausible readings and a change in at least one channel. Allow several
samples because successive readings can quantize to the same value.

  $ barometer_check_live "$iio" processed
  [0-9]+([.][0-9]+)? [0-9]+([.][0-9]+)? (re)
  [0-9]+([.][0-9]+)? [0-9]+([.][0-9]+)? (re)

The plugin publishes pressure in Pa. Compare it with a fresh sysfs reading
using the default 30 Pa pressure accuracy as the tolerance.

  $ barometer=Device.X_PRPLWARE-COM_Barometer.Data

  $ barometer_wait "$barometer"
  Device.X_PRPLWARE-COM_Barometer.Data matched * (glob)

  $ entry=$(barometer_entry "$barometer") && printf '%s\n' "$entry"
  <senml [^>]*n="pressure"[^>]* u="Pa"[^>]* v="[0-9]+([.][0-9]+)?"[^>]*></senml> (re)

  $ barometer_check_pressure "$entry" "$iio" processed
  SenML [0-9]+([.][0-9]+)? Pa, sysfs [0-9]+([.][0-9]+)? kPa (re)

DeviceInfo publishes the barometer data in Location.2.

  $ location=Device.DeviceInfo.Location.2.DataObject

  $ barometer_wait "$location"
  Device.DeviceInfo.Location.2.DataObject matched * (glob)

  $ barometer_entry "$location"
  <senml [^>]*n="pressure"[^>]* u="Pa"[^>]* v="[0-9]+([.][0-9]+)?"[^>]*></senml> (re)
