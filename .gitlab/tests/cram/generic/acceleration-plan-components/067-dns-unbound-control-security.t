Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"

Verify that the Unbound remote-control Unix domain socket for unbound-lo exists and is a socket:

  $ R "test -S /var/run/unbound-lo.sock"

Verify that the unbound-lo control socket has strict access controls (0660, owner tr181_app, group tr181_app):

  $ R "ls -l /var/run/unbound-lo.sock | awk '{print \$1, \$3, \$4}'"
  srw-rw---- tr181_app tr181_app

Verify that the Unbound remote-control Unix domain socket for unbound-br-lan exists and is a socket:

  $ R "test -S /var/run/unbound-br-lan.sock"

Verify that the unbound-br-lan control socket has strict access controls (0660, owner tr181_app, group tr181_app):

  $ R "ls -l /var/run/unbound-br-lan.sock | awk '{print \$1, \$3, \$4}'"
  srw-rw---- tr181_app tr181_app

Verify that nothing listens on TCP port 8953 (unbound-control is only reachable via UDS):

  $ R "netstat -ltn | grep -q ':8953 '"
  [1]

Sanity check: netstat works and shows the DNS listeners:

  $ R "netstat -ltn | grep -c ':53 '"
  [1-9]\d* (re)
