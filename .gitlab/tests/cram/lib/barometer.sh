# Hardware barometer checks shared by the board-specific cram suites.
# Source after lib/dm.sh with R set to the DUT command.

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

barometer_pressure_xml='<senml [^>]*n="pressure"[^>]* u="Pa"[^>]*>[^<]*</senml>'

# barometer_wait PATH and barometer_entry PATH use the named data model parameter.
barometer_wait() {
    dm_wait "$1" "$barometer_pressure_xml"
}

barometer_entry() {
    dm_get "$1" | xml_entry "$barometer_pressure_xml"
}

# barometer_check_pressure SENML_ENTRY IIO_PATH MODE
barometer_check_pressure() (
    pa=$(printf '%s\n' "$1" | sed -n 's/.* v="\([0-9.]*\)".*/\1/p')
    sample=$(barometer_sample "$2" "$3") || return 1
    printf '%s\n' "$sample" |
        awk -v pa="$pa" '{
            delta = pa - 1000 * $1
            printf "SenML %s Pa, sysfs %s kPa\n", pa, $1
            if (pa !~ /^[0-9]+([.][0-9]+)?$/ || delta < -30 || delta > 30) exit 1
        }'
)
