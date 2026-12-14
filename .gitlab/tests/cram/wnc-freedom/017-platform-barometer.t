Verify the Freedom barometer through IIO.

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

  $ . "$TESTDIR/../lib/barometer.sh"

The I2C bus number can vary. Use the IIO child of the BMP580 bound at 0x46.

  $ iio=$(barometer_find bmp390 0046 processed) && printf '%s\n' "$iio"
  /sys/bus/i2c/drivers/bmp390/[0-9]+-0046/iio:device[0-9]+ (re)

Require plausible readings and a change in at least one channel. Allow several
samples because successive readings can quantize to the same value.

  $ barometer_check_live "$iio" processed
  [0-9]+([.][0-9]+)? [0-9]+([.][0-9]+)? (re)
  [0-9]+([.][0-9]+)? [0-9]+([.][0-9]+)? (re)

Check that tr181-barometer runs as tr181_app. Both Barometer and Location.2
must report pressure within 30 Pa of a fresh IIO sample.

  $ . "$TESTDIR/../lib/dm.sh"

  $ barometer_check_dm "$iio" processed
  tr181-barometer restarted
  Device.X_PRPLWARE-COM_Barometer.Data matched * (glob)
  Device.DeviceInfo.Location.2.DataObject matched * (glob)
  Barometer [0-9]+([.][0-9]+)? Pa, Location.2 [0-9]+([.][0-9]+)? Pa, sysfs [0-9]+([.][0-9]+)? kPa (re)
