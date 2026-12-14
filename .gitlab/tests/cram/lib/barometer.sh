# Hardware barometer checks shared by the board-specific cram suites.
# Set R to the DUT command before sourcing this file.

_barometer_attributes() {
    case "$1" in
        linear)
            echo 'in_pressure_raw in_pressure_offset in_pressure_scale in_temp_raw in_temp_offset in_temp_scale'
            ;;
        processed)
            echo 'in_pressure_input in_temp_input'
            ;;
        *)
            return 1
            ;;
    esac
}

# barometer_find DRIVER I2C_ADDRESS MODE
barometer_find() (
    attributes=$(_barometer_attributes "$3") || return 1
    R "for dev in /sys/bus/i2c/drivers/'$1'/*-'$2'/iio:device*; do
        for attribute in $attributes; do
            [ -r \"\$dev/\$attribute\" ] || continue 2
        done
        printf '%s\\n' \"\$dev\"
        exit 0
    done
    exit 1"
)

# barometer_sample IIO_PATH MODE : print pressure in kPa and temperature in m°C.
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
            /^-?[0-9]+([.][0-9]+)?$/ { count++; value[NR] = $1 }
            END {
                expected = mode == "linear" ? 6 : 2
                if (NR != expected || count != expected) exit 1
                if (mode == "linear") {
                    pressure = (value[1] + value[2]) * value[3]
                    temperature = (value[4] + value[5]) * value[6]
                } else {
                    pressure = value[1]
                    temperature = value[2]
                }
                if (pressure < 85 || pressure > 108 ||
                    temperature < 15000 || temperature > 70000) exit 1
                printf "%.9f %.9f\n", pressure, temperature
            }'
)

# barometer_check_live IIO_PATH MODE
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

# Extract the value only from the pressure entry with the expected unit.
_barometer_pressure() (
    entry=$(dm_get "$1" | xml_entry "$2[^>]*>[^<]*</senml>") || {
        printf '%s\n' "$entry" >&2
        return 1
    }
    printf '%s\n' "$entry" | senml_value pressure
)

# barometer_check_dm IIO_PATH MODE (source lib/dm.sh first)
barometer_check_dm() (
    data=Device.X_PRPLWARE-COM_Barometer.Data
    location=Device.DeviceInfo.Location.2.DataObject
    pressure='<senml[^>]* n="pressure"[^>]* u="Pa"'

    # The generic fixture overrides the path at service start. Require the
    # normal environment and restart to discard any cached fixture reading.
    R '. /etc/environment && test -z "$BAROMETER_IIO_PATH"' || {
        echo "Expected automatic IIO discovery after fixture cleanup"
        return 1
    }
    svc_restart tr181-barometer || return 1
    # Until registration, ba-cli can return a diagnostic instead of JSON.
    R "ubus -t 20 wait_for Device.X_PRPLWARE-COM_Barometer" || return 1
    dm_wait "$data" "$pressure" || return 1
    R "pgrep -x -u tr181_app tr181-barometer >/dev/null" || {
        echo "tr181-barometer is not running as tr181_app"
        return 1
    }

    # Location may publish a neighbouring sample. Compare both entries
    # with the same fresh IIO reading using the sensor accuracy in Pa.
    dm_wait "$location" "$pressure" || return 1
    pa=$(_barometer_pressure "$data" "$pressure") || return 1
    location_pa=$(_barometer_pressure "$location" "$pressure") || return 1
    sample=$(barometer_sample "$@") || return 1
    printf '%s\n' "$sample" |
        awk -v pa="$pa" -v loc="$location_pa" '
            function matches(value, reference, delta) {
                # Preserve the six decimal places left after kPa to Pa.
                delta = sprintf("%.6f", value - reference) + 0
                return value ~ /^[0-9]+([.][0-9]+)?$/ && delta >= -30 && delta <= 30
            }
            {
                printf "Barometer %s Pa, Location.2 %s Pa, sysfs %s kPa\n", pa, loc, $1
                if (!matches(pa, 1000 * $1) || !matches(loc, 1000 * $1)) exit 1
            }'
)
