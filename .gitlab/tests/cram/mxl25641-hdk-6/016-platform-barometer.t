Verify the OSPv2 barometer through IIO.

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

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

Check that tr181-barometer runs as tr181_app. Both Barometer and Location.2
must report pressure within 30 Pa of a fresh IIO sample.

  $ . "$TESTDIR/../lib/dm.sh"

  $ barometer_check_dm "$iio" linear
  tr181-barometer restarted
  Device.X_PRPLWARE-COM_Barometer.Data matched * (glob)
  Device.DeviceInfo.Location.2.DataObject matched * (glob)
  Barometer [0-9]+([.][0-9]+)? Pa, Location.2 [0-9]+([.][0-9]+)? Pa, sysfs [0-9]+([.][0-9]+)? kPa (re)
