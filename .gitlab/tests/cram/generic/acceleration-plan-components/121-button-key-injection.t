Skip boards without Reset and WPS buttons.

  $ case "$DUT_BOARD" in qemu-x86-64|turris-omnia) exit 80;; esac

Inject each button's key on the input device that advertises it. Use the
Pressed action on each button to latch delivery in its Event.1.Min field.

  $ python3 -u "${TESTDIR}/../../scripts/button-key-injection/verify.py"
  Reset: only its Pressed marker changed
  WPS: only its Pressed marker changed
