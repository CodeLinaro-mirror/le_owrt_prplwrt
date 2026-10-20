Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Check if overlay support was enabled and mounted:
  $ OVERLAY_ENABLED=$(R "grep '^CONFIG_PRPL_ALLOW_OVERLAYFS_ON_ROOTFS=y' /etc/build.config; true")
  $ OVERLAY_MOUNTED=$(R "mount | grep ' / type overlay '; true")
  $ if [ -z "$OVERLAY_ENABLED" -a -z "$OVERLAY_MOUNTED" ]; then
  >   echo "PASS: overlay disabled"
  > elif [  -n "$OVERLAY_ENABLED" -a -n "$OVERLAY_MOUNTED" ]; then
  >   echo "PASS: overlay enabled"
  > elif [ -z "$OVERLAY_ENABLED" -a -n "$OVERLAY_MOUNTED" ]; then
  >   echo "FAIL: overlay mounted although it was disabled"
  > else
  >   echo "FAIL: overlay not mounted although it was enabled"
  > fi
  PASS: .* (re)

Verify writable partitions are mounted with noexec:
  $ R 'for d in /cfg /tmp /downloads; do \
  > touch $d/testfile && chmod a+x $d/testfile && echo "$d/testfile executable created"; \
  > $d/testfile 2>/dev/null && echo "can execute $d/testfile" || echo "cannot execute $d/testfile"; \
  > rm -f $d/testfile; done'
  /cfg/testfile executable created
  cannot execute /cfg/testfile
  /tmp/testfile executable created
  cannot execute /tmp/testfile
  /downloads/testfile executable created
  cannot execute /downloads/testfile

Skip next tests on builds with overlay:
  $ [ -z "$OVERLAY_ENABLED" ] || exit 0

Check there are no unexpected writable partitions:
  $ R 'mount | egrep -v " on /(cfg|tmp|perm|sys|proc|lcm|dev|downloads|security/initramfs)[ /]" | grep -w rw; exit 0'

Verify /etc/{config,group,passwd,shadow} inodes are symlinks to /cfg/etc:
  $ R 'for f in /etc/config /etc/group /etc/passwd /etc/shadow; do readlink $f; done'
  /cfg/etc/config
  /cfg/etc/group
  /cfg/etc/passwd
  /cfg/etc/shadow
