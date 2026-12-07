Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check that we've correct system info:

  $ R "ba-cli -j -l 'system.board()' | grep '^\[' | jsonfilter -e '@[0].system' -e '@[0].model' -e '@[0].board_name'"
  ARMv8 Processor rev 0
  MediaTek / Arcadyan - Mozart
  arcadyan,mozart
