SPDX-FileCopyrightText: Copyright (c) 2026 Consult Red
Create R alias:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ R logger -t cram "Starting $TESTFILE"

Skip unless the image has the test CA bundle of softhsm2:

  $ R "test -d /usr/share/ca-certificates/test" || exit 80

  $ name() { R "ba-cli -l 'Device.Security.CABundle.$1.Name?' | sed '/^$/d' | tr -d '\"'"; }
  $ uri() { R "ba-cli 'Device.Security.CABundle.$1.$2()'" | sed -n 's/.*= "\(.*\)".*/\1/p'; }

The bundles are generated at build time, one ODL file per package:

  $ R "cd /etc/amx/tr181-security/defaults.d/ && grep -l 'Security.CABundle' *"
  00_default.odl
  01_test.odl

The bundles keep their names, instance numbers and URIs:

  $ name 1
  default
  $ name 2
  test
  $ uri default CADir
  file:///etc/ssl/certs
  $ uri default CAFile
  file:///etc/ssl/certs/ca-certificates.crt
  $ uri test CADir
  file:///usr/share/ca-certificates/test
  $ uri test CAFile
  file:///usr/share/ca-certificates/test/ca-certificate.crt

The files returned by CAFile() exist:

  $ R "test -s /etc/ssl/certs/ca-certificates.crt && test -s /usr/share/ca-certificates/test/ca-certificate.crt"

The test bundle file holds the certificates of its directory:

  $ R "cd /usr/share/ca-certificates/test && cat \$(ls *.crt | grep -v '^ca-certificate.crt$') | cmp - ca-certificate.crt"

Every certificate has a hash link and every hash link is named after its target's subject hash:

  $ for d in /etc/ssl/certs /usr/share/ca-certificates/test; do R "cd $d && c=0; l=0; for f in *.crt; do [ -L \"\$f\" ] || [ \"\$f\" = ca-certificate.crt ] || [ \"\$f\" = ca-certificates.crt ] || c=\$((c+1)); done; for f in *.[0-9]; do l=\$((l+1)); h=\$(openssl x509 -hash -noout -in \"\$f\"); case \"\$f\" in \$h.*) ;; *) echo \"bad link \$f\";; esac; done; [ \$c -eq \$l ] && echo \"$d ok\" || echo \"$d: \$c certificates, \$l links\""; done
  /etc/ssl/certs ok
  /usr/share/ca-certificates/test ok
