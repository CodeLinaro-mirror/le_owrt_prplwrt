Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check that we've correct system info:

  $ R "ba-cli -j -l 'system.board()' | grep '^\[' | jsonfilter -e '@[0].system' -e '@[0].model' -e '@[0].board_name'"
  Intel(R) Atom(TM) Quad IA CPU  @ 2.49GHz
  mxl,osp-tb341-v2
  mxl,lgm
