Verify the Freedom barometer through IIO.

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

  $ . "$TESTDIR/../lib/barometer.sh"

The I2C bus number can vary. Use the IIO child of the BMP580 bound at 0x46.

  $ iio=$(barometer_find bmp280 0046 processed) && printf '%s\n' "$iio"
  /sys/bus/i2c/drivers/bmp280/[0-9]+-0046/iio:device[0-9]+ (re)

Require plausible readings and a change in at least one channel. Allow several
samples because successive readings can quantize to the same value.

  $ barometer_check_live "$iio" processed
  [0-9]+([.][0-9]+)? [0-9]+([.][0-9]+)? (re)
  [0-9]+([.][0-9]+)? [0-9]+([.][0-9]+)? (re)
