# Hardware barometer checks shared by the board-specific cram suites.
# Set R to the DUT command before sourcing this file.

# _barometer_attributes MODE : validate MODE (linear|processed) and print its
# sysfs attribute names.
_barometer_attributes() {
    case "$1" in
        linear)
            echo \
                'in_pressure_raw in_pressure_offset in_pressure_scale' \
                'in_temp_raw in_temp_offset in_temp_scale'
            ;;
        processed)
            echo 'in_pressure_input in_temp_input'
            ;;
        *)
            return 1
            ;;
    esac
}

# barometer_find DRIVER I2C_ADDRESS MODE : find an IIO device with readable
# MODE attributes and print its sysfs path.
barometer_find() (
    attributes=$(_barometer_attributes "$3") || return 1

    R "
        for dev in /sys/bus/i2c/drivers/'$1'/*-'$2'/iio:device*; do
            for attribute in $attributes; do
                [ -r \"\$dev/\$attribute\" ] || continue 2
            done

            printf '%s\\n' \"\$dev\"
            exit 0
        done

        exit 1
    "
)

# barometer_sample IIO_PATH MODE : verify reading count and physical ranges,
# and print pressure (kPa) and temperature (m°C).
barometer_sample() (
    attributes=$(_barometer_attributes "$2") || return 1

    set -f
    files=

    for attribute in $attributes; do
        files="$files '$1/$attribute'"
    done

    readings=$(R "cat$files") || return 1

    printf '%s\n' "$readings" |
        awk -v mode="$2" '
            /^-?[0-9]+([.][0-9]+)?$/ {
                count++
                value[NR] = $1
            }

            END {
                expected = (mode == "linear") ? 6 : 2
                if (NR != expected || count != expected) exit 1

                if (mode == "linear") {
                    pressure = (value[1] + value[2]) * value[3]
                    temperature = (value[4] + value[5]) * value[6]
                } else {
                    pressure = value[1]
                    temperature = value[2]
                }

                if (pressure < 85 || pressure > 108) exit 1
                if (temperature < 15000 || temperature > 70000) exit 1

                printf "%.9f %.9f\n", pressure, temperature
            }
        '
)

# barometer_check_live IIO_PATH MODE : poll up to 5 times for a changed sample;
# print both samples, or the repeated sample on failure.
barometer_check_live() (
    first=$(barometer_sample "$@") || return 1

    for _attempt in 1 2 3 4 5; do
        sleep 1
        next=$(barometer_sample "$@") || return 1

        if [ "$next" != "$first" ]; then
            printf '%s\n' "$first" "$next"
            return 0
        fi
    done

    echo "Repeated pressure and temperature: $first"
    return 1
)

# _barometer_pressure DM_PATH ENTRY_PREFIX : check for a matching SenML
# pressure element and print its value (or the mismatch on stderr).
_barometer_pressure() (
    entry=$(dm_decoded_value "$1" | xml_entry "$2[^>]*>[^<]*</senml>") || {
        printf '%s\n' "$entry" >&2
        return 1
    }

    printf '%s\n' "$entry" | senml_value pressure
)

# barometer_check_dm IIO_PATH MODE : verify Barometer and Location.2 pressure
# against sysfs within 30 Pa. Source lib/dm.sh first.
barometer_check_dm() (
    data=Device.X_PRPLWARE-COM_Barometer.Data
    location=Device.DeviceInfo.Location.2.DataObject
    pressure='<senml[^>]* n="pressure"[^>]* u="Pa"'

    # After fixture cleanup, allow automatic discovery or a configured
    # path to the same IIO device found through the board's I2C driver.
    R "
        . /etc/environment || exit 1
        [ -n \"\$BAROMETER_IIO_PATH\" ] || exit 0

        configured=\$(readlink -f \"\$BAROMETER_IIO_PATH\") || exit 1
        sensor=\$(readlink -f '$1') || exit 1
        [ \"\$configured\" = \"\$sensor\" ]
    " || {
        echo "Expected BAROMETER_IIO_PATH to be empty or resolve to $1"
        return 1
    }

    # Discard any cached fixture reading.
    svc_restart tr181-barometer || return 1

    # Until registration, ba-cli can return a diagnostic instead of JSON.
    R "ubus -t 20 wait_for Device.X_PRPLWARE-COM_Barometer" || return 1

    dm_wait_for_value "$data" "$pressure" || return 1

    # Location may publish a neighbouring sample. Compare both entries
    # with the same fresh IIO reading using the sensor accuracy in Pa.
    dm_wait_for_value "$location" "$pressure" || return 1

    pa=$(_barometer_pressure "$data" "$pressure") || return 1
    location_pa=$(_barometer_pressure "$location" "$pressure") || return 1
    sample=$(barometer_sample "$@") || return 1

    printf '%s\n' "$sample" |
        awk -v pa="$pa" -v loc="$location_pa" '
            function matches(value, reference, delta) {
                if (value !~ /^[0-9]+([.][0-9]+)?$/) return 0

                # Preserve the six decimal places left after kPa to Pa.
                delta = sprintf("%.6f", value - reference) + 0
                return delta >= -30 && delta <= 30
            }

            {
                printf "Barometer %s Pa, Location.2 %s Pa, sysfs %s kPa\n", pa, loc, $1

                if (!matches(pa, 1000 * $1) || !matches(loc, 1000 * $1)) exit 1
            }
        '
)
