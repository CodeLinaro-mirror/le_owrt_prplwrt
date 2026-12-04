Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check that expected DTS aliases are provided for ethernet interfaces:

  $ R 'cd /sys/firmware/devicetree/base
  > for eth_label in $(find -name label); do
  >   if [ "$(cat ${eth_label/label/device_type} 2>/dev/null)" != "network" ]; then
  >     continue
  >   fi
  >   eth_device="${eth_label/\/label/}"
  >   eth_intf="$(cat ${eth_label})"
  >   eth_aliases="$(cd aliases; grep -l "${eth_device/\./}" $(ls * | grep -Ev -e 'label-mac-device' -e '^ethernet[0-9]+$' | grep -E '^[-0-9a-z]+$'))"
  >   for eth_alias in $eth_aliases; do
  >      echo "intf=${eth_intf} => alias=${eth_alias}"
  >      break;
  >   done
  > done | LC_ALL=C sort'
  intf=lan1 => alias=lan1
  intf=lan2 => alias=lan2
  intf=lan3 => alias=lan3
  intf=lan4 => alias=lan4
  intf=wan => alias=wan

Check that ethernet-manager configuration contains expected CPE aliases based on DTS aliases:

  $ R "ba-cli -j -l Ethernet.Interface.*.Alias?" | jq -r '.[0] | to_entries[] | .value.Alias' | LC_ALL=C sort
  cpe-lan1
  cpe-lan2
  cpe-lan3
  cpe-lan4
  cpe-wan

Check that we've WPS gpio key available:

  $ R "cat /sys/firmware/devicetree/base/soc@0/gpio_keys_polled/button@1/label"
  wps\x00 (no-eol) (esc)

  $ R "hexdump -s2 -n2 -e '1/1 \"0x%02x \"' /sys/firmware/devicetree/base/soc@0/gpio_keys_polled/button@1/linux,code"
  0x02 0x11  (no-eol)

Check that we've Reset gpio key available:

  $ R "cat /sys/firmware/devicetree/base/soc@0/gpio_keys_polled/button@2/label"
  reset\x00 (no-eol) (esc)

  $ R "hexdump -s2 -n2 -e '1/1 \"0x%02x \"' /sys/firmware/devicetree/base/soc@0/gpio_keys_polled/button@2/linux,code"
  0x01 0x98  (no-eol)

Check that the polled device is the only input device with keys:

  $ R 'lua - <<"EOF"
  > local name
  > for line in io.lines("/proc/bus/input/devices") do
  >   if line:match("^I: ") then
  >     name = nil
  >   elseif line:match("^N: Name=") then
  >     name = line:match([[^N: Name="([^"]*)"$]])
  >   elseif line:match("^B: KEY=") then
  >     print(name or "Unknown key device")
  >   end
  > end
  > EOF'
  ([^"]*:)?gpio_keys_polled (re)

Check that neither button requests an interrupt:

  $ R "grep -iwE 'wps|reset' /proc/interrupts"
  [1]

Check that TLMM pins 12 and 56 are configured as GPIO inputs when GPIO debugfs is readable:

  $ R 'if [ -r /sys/kernel/debug/gpio ]; then
  >   lua - <<"EOF"
  > local tlmm
  > local gpio_inputs = {}
  > for line in io.lines("/sys/kernel/debug/gpio") do
  >   if line:match("^gpiochip%d+:") then
  >     tlmm = line:match("1000000%.pinctrl")
  >   elseif tlmm then
  >     local pin = line:match("^%s*(%S+)")
  >     if pin == "gpio12" or pin == "gpio56" then
  >       local direction, mux = line:match("^%s*%S+%s+%S+%s+(%S+)%s+%S+%s+(%S+)")
  >       if direction == "in" and mux == "func0" then
  >         gpio_inputs[pin] = true
  >       else
  >         print(line)
  >       end
  >     end
  >   end
  > end
  > if not (gpio_inputs.gpio12 and gpio_inputs.gpio56) then
  >   os.exit(1)
  > end
  > print("Button GPIOs present")
  > EOF
  > else
  >   echo "GPIO debugfs unavailable"
  > fi'
  (Button GPIOs present|GPIO debugfs unavailable) (re)
