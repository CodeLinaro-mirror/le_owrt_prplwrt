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
