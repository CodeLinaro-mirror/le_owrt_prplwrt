#!/bin/bash

ssh "root@$TARGET_LAN_IP" "sed -i 's/CHECK_SECONDS=300/CHECK_SECONDS=30/g' /usr/lib/ddns/dynamic_dns_updater.sh"
ssh "root@$TARGET_LAN_IP" "i=200; while ! ba-cli 'DynamicDNS.?0' 2>/dev/null | grep -q '^DynamicDNS\.'; do i=\$((i - 1)); [ \"\$i\" -gt 0 ] || exit 1; sleep 1; done"

# Get server index from name because path search is not possible while adding a paramater
# "DynamicDNS.Server.[Name=='uci_dyndns.org']." -> "DynamicDNS.Server.9."
dns_server_path() {
	ssh "root@$TARGET_LAN_IP" "ba-cli \"DynamicDNS.Server.[Name=='$1'].?\" | grep -v \"^>\" | head -1"
}

# tr181-dynamicdns adds uci_dyndns.org from ddns-scripts only when its config lets it
# populate the ddns-scripts servers. Otherwise, add a server with the same settings, so
# that CDRouter receives the same dyndns.org update request.
dnsServerPath="$(dns_server_path uci_dyndns.org)"
case "$dnsServerPath" in
DynamicDNS.Server.*)
	ssh "root@$TARGET_LAN_IP" "ba-cli '${dnsServerPath}CheckInterval=60'"
	;;
*)
	ssh "root@$TARGET_LAN_IP" "\
		ba-cli 'DynamicDNS.Server.+{ \
			\"Alias\"=\"cdrouter\", \
			\"Name\"=\"cdrouter_dyndns.org\", \
			\"ServiceName\"=\"dyndns.org\", \
			\"Protocol\"=\"HTTP\", \
			\"ServerAddress\"=\"members.dyndns.org\", \
			\"CheckInterval\"=60}' \
	"
	dnsServerPath="$(dns_server_path cdrouter_dyndns.org)"
	;;
esac

ssh "root@$TARGET_LAN_IP" "\
	ba-cli 'DynamicDNS.Client.+{ \
		\"Alias\"=\"cdrouter\", \
		\"Server\"=\"${dnsServerPath}\", \
		\"Interface\"=\"Device.IP.Interface.2.\", \
		\"Username\"=\"qacafe\", \
		\"Password\"=\"qacafe123\", \
		\"Enable\"=1}' \
"
ssh "root@$TARGET_LAN_IP" "\
	ba-cli 'DynamicDNS.Client.[Alias==\"cdrouter\"].Hostname.+{ \
		\"Name\"=\"cpe01.prplOS.prplfoundation.org\", \
		\"Enable\"=1}' \
"
ssh "root@$TARGET_LAN_IP" "ba-cli 'DynamicDNS.Client.[Alias==\"cdrouter\"].?2'"
