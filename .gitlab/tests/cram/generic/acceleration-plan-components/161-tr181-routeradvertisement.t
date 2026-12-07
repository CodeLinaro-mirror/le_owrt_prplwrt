PPW-1906. An enabled LAN router advertisement must report Error_Misconfigured
when IPv6 is disabled globally or on the IP interface it advertises on:

  $ alias R="${CRAM_REMOTE_COMMAND:-sh -c}"

  $ . "$TESTDIR/script_functions_routing.sh"

  $ check_param() {
  >   wait_param "$1" "$2" || return 1
  >   printf '%s=%s\n' "$1" "$2"
  > }

  $ require_param() { check_param "$@" || exit 1; }

  $ set_param() {
  >   R "ba-cli -l $1=$2" | awk -v path="$1" 'NF { print path "=" $0 }'
  > }

Find the IP interface referenced by the LAN router advertisement:

  $ ra=RouterAdvertisement.InterfaceSetting.lan

  $ iface=$(get_param "$ra.Interface")

  $ interface_ipv6="${iface}IPv6Enable"

Check that IPv6 and the LAN advertisement are enabled before changing the DUT:

  $ require_param IP.IPv6Enable 1
  IP.IPv6Enable=1

  $ require_param "$interface_ipv6" 1
  Device.IP.Interface.*.IPv6Enable=1 (glob)

  $ require_param "$ra.Status" Enabled
  RouterAdvertisement.InterfaceSetting.lan.Status=Enabled

Disable IPv6 on the advertised interface, check the status, then restore IPv6:

  $ set_param "$interface_ipv6" 0
  Device.IP.Interface.*.IPv6Enable=0 (glob)

  $ check_param "$ra.Status" Error_Misconfigured
  RouterAdvertisement.InterfaceSetting.lan.Status=Error_Misconfigured

  $ set_param "$interface_ipv6" 1
  Device.IP.Interface.*.IPv6Enable=1 (glob)

  $ check_param "$ra.Status" Enabled
  RouterAdvertisement.InterfaceSetting.lan.Status=Enabled

Disable IPv6 globally, check the same advertisement, then restore IPv6:

  $ set_param IP.IPv6Enable 0
  IP.IPv6Enable=0

  $ check_param "$ra.Status" Error_Misconfigured
  RouterAdvertisement.InterfaceSetting.lan.Status=Error_Misconfigured

  $ set_param IP.IPv6Enable 1
  IP.IPv6Enable=1

  $ check_param "$ra.Status" Enabled
  RouterAdvertisement.InterfaceSetting.lan.Status=Enabled
