Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Skip test on urx851-b0-dk-pon as it has real PON and thus mocking is not needed:

  $ [ "$DUT_BOARD" = "urx851-b0-dk-pon" ] && exit 80
  [1]

Install mod-xpon-prpl-mock package:

# The package comes from the x86_64 build's bin/ artifact (DUT_ARCH_PACKAGES_PATH); without it the test skips unless CRAM_REQUIRE_PACKAGES=1 makes the gap fatal, as CI does.
  $ set -- "${CI_PROJECT_DIR}/${DUT_ARCH_PACKAGES_PATH}"/feed_prplos/mod-xpon-prpl-mock*.ipk; if [ ! -f "$1" ]; then [ "${CRAM_REQUIRE_PACKAGES:-}" = "1" ] || exit 80; printf 'missing %s\n' "$1"; false; fi
  $ scp -O ${CI_PROJECT_DIR}/${DUT_ARCH_PACKAGES_PATH}/feed_prplos/mod-xpon-prpl-mock*.ipk "root@${TARGET_LAN_IP}:/tmp/"
  $ R "opkg install --force-reinstall /tmp/mod-xpon-prpl-mock*.ipk"
  No packages removed.
  Installing mod-xpon-prpl-mock .* to root... (re)
  Configuring mod-xpon-prpl-mock.

Stop tr181-xpon service:

  $ R "/etc/init.d/tr181-xpon stop" > /dev/null 2>&1

Check that there is no Transceiver.1 datamodel available:

  $ R "ba-cli -l 'XPON.ONU.1.ANI.1.Transceiver.1.?0'" | awk NF
  ERROR: XPON.ONU.1.ANI.1.Transceiver.1. not found.

Start tr181-xpon service and mock:

  $ R "/etc/init.d/tr181-xpon start" > /dev/null 2>&1
  $ R "i=10; while ! ba-cli 'XPON.ONUNumberOfEntries?' 2>/dev/null | grep -q '^XPON\.ONUNumberOfEntries='; do i=\$((i - 1)); [ \"\$i\" -gt 0 ] || exit 1; sleep 1; done"

  $ R "( /opt/prplos/usr/bin/xpon-onu-hal-mock | logger -t xpon-onu-hal-mock ) &"
  $ R "i=30; while ! ba-cli 'XPON.ONU.1.ANI.1.Transceiver.1.?0' 2>/dev/null | grep -q '^XPON\.ONU\.1\.ANI\.1\.Transceiver\.1\.'; do i=\$((i - 1)); [ \"\$i\" -gt 0 ] || exit 1; sleep 1; done"

Check that Transceiver.1 datamodel is properly available:

  $ R "ba-cli -j -l 'protected; XPON.ONU.1.ANI.1.Transceiver.1.?0' | grep '^\[{' | jsonfilter -e '@[0][*].VendorName' -e '@[0][*].PONMode' -e '@[0][*].VendorRevision' | sort"
  MyVendorName
  Version_1
  XGS-PON

Check that there is no Transceiver.2 datamodel available:

  $ R "ba-cli -l 'XPON.ONU.1.ANI.1.Transceiver.2.?0'" | awk NF
  ERROR: XPON.ONU.1.ANI.1.Transceiver.2. not found.

Add Transceiver.2 instance:

  $ R "/opt/prplos/usr/bin/xpon-onu-hal-mock-dbgtool add_instance"
  $ R "i=30; while ! ba-cli 'XPON.ONU.1.ANI.1.Transceiver.2.?0' 2>/dev/null | grep -q '^XPON\.ONU\.1\.ANI\.1\.Transceiver\.2\.'; do i=\$((i - 1)); [ \"\$i\" -gt 0 ] || exit 1; sleep 1; done"

Check that Transceiver.1 datamodel is properly available:

  $ R "ba-cli -j -l 'protected; XPON.ONU.1.ANI.1.Transceiver.2.?0' | grep '^\[{' | jsonfilter -e '@[0][*].VendorName' -e '@[0][*].PONMode' -e '@[0][*].VendorRevision' | sort"
  
  NG-PON2
  SomeOtherVendor

Remove Transceiver.2 instance:

  $ R "/opt/prplos/usr/bin/xpon-onu-hal-mock-dbgtool remove_instance ; sleep 1"

Check that there is no Transceiver.2 datamodel available:

  $ R "ba-cli -l 'XPON.ONU.1.ANI.1.Transceiver.2.?0'" | awk NF
  ERROR: XPON.ONU.1.ANI.1.Transceiver.2. not found.

Cleanup:

  $ R "pkill -9 -f xpon-onu-hal-mock" > /dev/null 2>&1
  $ R "/etc/init.d/tr181-xpon restart" > /dev/null 2>&1

  $ R "opkg remove mod-xpon-prpl-mock"
  Removing package mod-xpon-prpl-mock from root...
