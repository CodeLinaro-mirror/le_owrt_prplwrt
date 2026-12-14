Check which DeviceInfo parameters are public:

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ R 'cat /etc/acl/untrusted/deviceinfo-manager.json' > deviceinfo-acl.json
  $ jq -r 'keys[]' deviceinfo-acl.json > public-paths
  $ cat public-paths
  Device.DeviceInfo.AdditionalSoftwareVersion
  Device.DeviceInfo.BaseMACAddress
  Device.DeviceInfo.Description
  Device.DeviceInfo.DeviceStatus
  Device.DeviceInfo.HardwareVersion
  Device.DeviceInfo.Manufacturer
  Device.DeviceInfo.ManufacturerOUI
  Device.DeviceInfo.ModelName
  Device.DeviceInfo.ProductClass
  Device.DeviceInfo.SerialNumber
  Device.DeviceInfo.SoftwareVersion
  Device.DeviceInfo.UpTime

Check that each non-protected public parameter can be read without signing in:

  $ deviceinfo=http://192.168.1.1/serviceElements/Device.DeviceInfo
  $ for p in AdditionalSoftwareVersion Description HardwareVersion Manufacturer ManufacturerOUI ModelName ProductClass SerialNumber SoftwareVersion UpTime; do
  >   curl -fsS --max-time 3 "$deviceinfo.$p" | jq -er '.[].parameters | keys[]' || echo "FAILED $p"
  > done
  AdditionalSoftwareVersion
  Description
  HardwareVersion
  Manufacturer
  ManufacturerOUI
  ModelName
  ProductClass
  SerialNumber
  SoftwareVersion
  UpTime

Check that protected parameters and non-public DeviceInfo parameters require authentication:

  $ deviceinfo=http://192.168.1.1/serviceElements/Device.DeviceInfo
  $ status() { curl -sS --max-time 3 -o /dev/null -w '%{http_code}\n' "$@"; }
  $ status "$deviceinfo.BaseMACAddress"
  401
  $ status "$deviceinfo.DeviceStatus"
  401
  $ status "$deviceinfo.FriendlyName"
  401
  $ process_count="$deviceinfo.ProcessStatus.ProcessNumberOfEntries"
  $ status "$process_count"
  401
  $ status "$deviceinfo."
  401
  $ curl -sS --max-time 3 "$deviceinfo." | grep -qE 'FriendlyName|ProcessStatus' || echo "anonymous object read exposes no protected children"
  anonymous object read exposes no protected children

Check we can get protected parameters:

  $ session_id=$(curl --silent -X POST "http://192.168.1.1/session" --data '{"username":"admin","password":"admin"}' --max-time 3 | jq -r .sessionID)
  $ status -H "Authorization: bearer $session_id" "$process_count"
  200
  $ for p in BaseMACAddress DeviceStatus FriendlyName; do
  >   status -H "Authorization: bearer $session_id" "$deviceinfo.$p"
  > done
  200
  200
  200
  $ curl -X GET "http://192.168.1.1/serviceElements/Device.Time.Client.1.Version" -H "Authorization: bearer $session_id" --silent --max-time 3
  [{"parameters":{"Version":4},"path":"Device.Time.Client.1."}] (no-eol)

Check we have working commands endpoint:

  $ curl --silent --max-time 3 \
  > -H "Authorization: bearer $session_id" \
  > -H "Content-type: application/json" "http://192.168.1.1/commands" \
  > --data '{ "sendresp": true, "command": "Device.ScheduleTimer()", "inputArgs": {"DelaySeconds":1}}'
  [{"outputArgs":{"ScheduleTimer":""},"executed":"Device.ScheduleTimer()"}] (no-eol)

Check that commands endpoint ACL is working:

  $ curl -i --silent --max-time 3 \
  > -H "Content-type: application/json" "http://192.168.1.1/commands" \
  > --data '{ "sendresp": true, "command": "Device.ScheduleTimer()", "inputArgs": {"DelaySeconds":1}}' | grep Forbidden
  HTTP/1.1 403 Forbidden\r (esc)

Check we cannot access protected datamodel sections:

  $ curl -X GET -i "http://192.168.1.1/serviceElements/Security." -H "Authorization: bearer $session_id" --silent --max-time 3 | grep Forbidden
  HTTP/1.1 403 Forbidden\r (esc)

Check that REST API is not usable with invalid credentials:

  $ curl -X POST -i "http://192.168.1.1/session" --data '{"username":"admin","password":"failure"}' --silent --max-time 3 | grep "Bad Request"
  HTTP/1.1 400 Bad Request\r (esc)
