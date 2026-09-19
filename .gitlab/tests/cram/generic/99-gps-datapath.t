tr181-gps data path: feed canned NMEA to gpsd and verify the GPS data model

  $ alias R="${CRAM_REMOTE_COMMAND:-}"
  $ R logger -t cram "Starting $TESTFILE"
  $ . "$TESTDIR/../lib/dm.sh"
  $ . "$TESTDIR/../lib/sensors.sh"

  $ R logger -t cram "Starting tr181-gps test ..."

  $ R "pgrep -f '[g]psd'"
  [0-9]+ (re)

  $ R "pgrep -f '[t]r181-gps'"
  [0-9]+ (re)

  $ R logger -t cram "Verify GPS DM exists:"

  $ R "ubus-cli 'Device.X_PRPLWARE-COM_GPS.?'" | grep -E '^Device\.X_PRPLWARE-COM_GPS\.$'
  Device.X_PRPLWARE-COM_GPS.
 
  $ R logger -t cram "Start gps feed"

Canned fix: 50.0755 N, 14.4378 E, 200 m MSL, 3D with 8 satellites. RMC gives
date/time, GGA altitude, and GST a 1.5 m by 1.2 m error ellipse at 45 degrees
that tr181-gps puts into PIDF-LO (without GST it falls back to a 50 m circle).
gpsd reads it from a FIFO:

  $ trap 'gps_feed_stop || echo "GPS fixture cleanup failed" >&2' 0
  $ trap 'exit 129' HUP
  $ trap 'exit 130' INT
  $ trap 'exit 143' TERM

  $ gps_feed_start "$TESTDIR/../lib/fix-prague.nmea" || exit 1
  gps feed started

  $ gps_fix_check || exit 1
  mode=3 lat=50.0755 lon=14.4378

  $ svc_restart tr181-gps
  tr181-gps restarted

  $ sleep 5

  $ R "/etc/init.d/deviceinfo-manager restart >/dev/null 2>&1 && echo restarted deviceinfo-manager"
  restarted deviceinfo-manager

  $ sleep 5

  $ dm_decoded_value Device.X_PRPLWARE-COM_GPS.Data | pidf_pos
  <gml:pos>50.07550000 14.43780000</gml:pos>

  $ dm_decoded_value Device.X_PRPLWARE-COM_GPS.Data | pidf_method
  <gp:method>gpsd</gp:method>

GST carries deterministic ellipse axes and orientation into GPS.Data:

  $ dm_decoded_value Device.X_PRPLWARE-COM_GPS.Data | tr '\n' ' ' | xml_entry '<gs:semiMajorAxis [^>]*> *1.500 *</gs:semiMajorAxis>'
  <gs:semiMajorAxis uom="urn:ogc:def:uom:EPSG::9001"> 1.500 </gs:semiMajorAxis>

  $ dm_decoded_value Device.X_PRPLWARE-COM_GPS.Data | tr '\n' ' ' | xml_entry '<gs:semiMinorAxis [^>]*> *1.200 *</gs:semiMinorAxis>'
  <gs:semiMinorAxis uom="urn:ogc:def:uom:EPSG::9001"> 1.200 </gs:semiMinorAxis>

  $ dm_decoded_value Device.X_PRPLWARE-COM_GPS.Data | tr '\n' ' ' | xml_entry '<gs:orientation [^>]*> *45.00 *</gs:orientation>'
  <gs:orientation uom="urn:ogc:def:uom:EPSG::9102"> 45.00 </gs:orientation>

  $ dm_decoded_value Device.X_PRPLWARE-COM_GPS.AltMSL
  200.0000

  $ R logger -t cram "Check if current GNSS data is updated in DeviceInfo.Location.1."

  $ dm_decoded_value Device.DeviceInfo.Location.1.DataObject | pidf_pos
  <gml:pos>50.07550000 14.43780000</gml:pos>

  $ test "$(dm_decoded_value Device.X_PRPLWARE-COM_GPS.Data)" = "$(dm_decoded_value Device.DeviceInfo.Location.1.DataObject)" && echo "GPS data matches DeviceInfo.Location.1"
  GPS data matches DeviceInfo.Location.1

  $ gps_feed_stop && trap - 0 HUP INT TERM
  gps feed stopped

  $ R logger -t cram "$TESTFILE finished!"
