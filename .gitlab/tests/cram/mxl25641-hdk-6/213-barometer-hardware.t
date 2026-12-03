Verify the OSPv2 barometer after the generic fixture test restores the service.

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ . "$TESTDIR/../lib/dm.sh"

The I2C bus number can vary. Use the IIO child of the ICP-201xx bound at 0x63.

  $ R lsmod | grep -E '^icp201xx[[:space:]]'
  icp201xx\s.* (re)
  $ iio=$(R 'for dev in /sys/bus/i2c/drivers/icp201xx/*-0063/iio:device*; do
  >     if [ -r "$dev/in_pressure_input" ] && [ -r "$dev/in_temp_input" ]; then
  >         printf "%s\n" "$dev"
  >         exit 0
  >     fi
  > done
  > exit 1') && printf '%s\n' "$iio"
  /sys/bus/i2c/drivers/icp201xx/[0-9]+-0063/iio:device[0-9]+ (re)

Require plausible readings and a change in at least one channel. Allow several
samples because successive readings can quantize to the same value.

  $ read_sample() {
  >     R "cat '$iio/in_pressure_input' '$iio/in_temp_input'" |
  >         awk '/^[0-9]+([.][0-9]+)?$/ { count++; value[NR] = $1 }
  >              END {
  >                  if (NR != 2 || count != 2 || value[1] < 85 || value[1] > 108 ||
  >                      value[2] < 15000 || value[2] > 70000) exit 1
  >                  print value[1], value[2]
  >              }'
  > }
  $ check_live_samples() {
  >     first=$(read_sample) || return 1
  >     for attempt in 1 2 3 4 5; do
  >         sleep 1
  >         next=$(read_sample) || return 1
  >         if [ "$next" != "$first" ]; then
  >             printf '%s\n' "$first" "$next"
  >             return 0
  >         fi
  >     done
  >     echo "Repeated pressure and temperature: $first"
  >     return 1
  > }
  $ check_live_samples
  [0-9]+([.][0-9]+)? [0-9]+([.][0-9]+)? (re)
  [0-9]+([.][0-9]+)? [0-9]+([.][0-9]+)? (re)

The plugin publishes pressure in Pa. Compare it with a fresh sysfs reading
using the default 30 Pa pressure accuracy as the tolerance.

  $ barometer=Device.X_PRPLWARE-COM_Barometer.Data
  $ location=Device.DeviceInfo.Location.2.DataObject
  $ pressure_xml='<senml [^>]*n="pressure"[^>]* u="Pa"[^>]*>[^<]*</senml>'
  $ dm_wait "$barometer" "$pressure_xml"
  Device.X_PRPLWARE-COM_Barometer.Data matched * (glob)
  $ R 'pgrep -x -u tr181_app tr181-barometer >/dev/null && echo "barometer runs as tr181_app"'
  barometer runs as tr181_app
  $ entry=$(dm_get "$barometer" | xml_entry "$pressure_xml") && printf '%s\n' "$entry"
  <senml [^>]*n="pressure"[^>]* u="Pa"[^>]* v="[0-9]+([.][0-9]+)?"[^>]*></senml> (re)
  $ pa=$(printf '%s\n' "$entry" | sed -n 's/.* v="\([0-9.]*\)".*/\1/p')
  $ sample=$(read_sample) && printf '%s\n' "$sample" |
  >     awk -v pa="$pa" '{
  >         delta = pa - 1000 * $1
  >         printf "SenML %s Pa, sysfs %s kPa\n", pa, $1
  >         if (pa !~ /^[0-9]+([.][0-9]+)?$/ || delta < -30 || delta > 30) exit 1
  >     }'
  SenML [0-9]+([.][0-9]+)? Pa, sysfs [0-9]+([.][0-9]+)? kPa (re)

DeviceInfo publishes the barometer data in Location.2.

  $ dm_wait "$location" "$pressure_xml"
  Device.DeviceInfo.Location.2.DataObject matched * (glob)
  $ dm_get "$location" | xml_entry "$pressure_xml"
  <senml [^>]*n="pressure"[^>]* u="Pa"[^>]* v="[0-9]+([.][0-9]+)?"[^>]*></senml> (re)
