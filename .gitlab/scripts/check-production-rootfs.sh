#!/bin/bash

root="${1:?usage: $0 <rootfs dir> [config.buildinfo]}"
buildinfo="${2:-}"
failed=0

fail() {
	echo "FAIL: $*"
	failed=1
}

pass() {
	echo "ok:   $*"
}

if [ ! -d "${root}/usr/lib/opkg/info" ]; then
	fail "${root} has no /usr/lib/opkg/info, not an image root filesystem"
fi

for pkg in prpl-webui tr181-rest-api amx-fcgi lighttpd tr181-httpaccess tcpdump; do
	if [ -e "${root}/usr/lib/opkg/info/${pkg}.control" ]; then
		fail "package ${pkg} is installed"
	else
		pass "package ${pkg} is not installed"
	fi
done

for bin in /usr/bin/nc /usr/bin/dbclient /usr/bin/ssh; do
	if [ -e "${root}${bin}" ] || [ -L "${root}${bin}" ]; then
		fail "${bin} is present"
	else
		pass "${bin} is not present"
	fi
done

if compgen -G "${root}/etc/build.*" > /dev/null; then
	fail "/etc/build.* files are present: $(cd "${root}/etc" && echo build.*)"
else
	pass "no /etc/build.* files"
fi

if grep -q "ttylogin='1'" "${root}/bin/config_generate"; then
	pass "console login asks for a password (ttylogin 1)"
elif ! grep -q '/usr/libexec/login.sh' "${root}/etc/inittab"; then
	pass "/etc/inittab starts no console login"
else
	fail "console gives a root shell without a password (ttylogin 0)"
fi

if grep -q '^root::' "${root}/etc/shadow"; then
	fail "root has an empty password in /etc/shadow"
else
	pass "root has no empty password in /etc/shadow"
fi

reset="${root}/etc/config/obuspa_param_reset.txt"
if [ -f "${reset}" ]; then
	if grep -q 'cdroutertest' "${reset}"; then
		fail "obuspa factory reset entries contain the CDRouter controller"
	else
		pass "obuspa factory reset entries have no CDRouter controller"
	fi
fi

if [ -e "${root}/usr/lib/amx/amx-fcgi/modules/mod-session-dummy.so" ]; then
	fail "the amx-fcgi dummy session controller is installed"
else
	pass "the amx-fcgi dummy session controller is not installed"
fi

if compgen -G "${root}/etc/amx/ssh_server/defaults.*/90-enable-lan-server.odl" > /dev/null; then
	fail "SSH server on LAN is enabled by the development defaults"
else
	pass "SSH server on LAN is not enabled by the development defaults"
fi

for odl in 90-change-root-user-password.odl 90-enable-ssh-users.odl; do
	if [ -e "${root}/etc/amx/tr181-usermanagement/tr181-usermanagement_defaults.d/${odl}" ]; then
		fail "users are enabled by the development defaults (${odl})"
	else
		pass "no development defaults ${odl}"
	fi
done

init="${root}/etc/init.d/tr181-usermanagement"
if [ -f "${init}" ]; then
	if grep -q -E 'DEFAULT_ADMIN_PASSWORD="[^"$]+"' "${init}"; then
		fail "tr181-usermanagement sets the admin password to admin"
	else
		pass "tr181-usermanagement has no default admin password"
	fi
fi

for pkg in tr069-discovery usp-discovery; do
	if [ -e "${root}/usr/lib/opkg/info/${pkg}.control" ]; then
		pass "package ${pkg} is installed"
	else
		fail "package ${pkg} is not installed"
	fi
done

if [ -n "${buildinfo}" ]; then
	for opt in CONFIG_KERNEL_SLUB_DEBUG CONFIG_KERNEL_PROC_PAGE_MONITOR CONFIG_INCLUDE_CONFIG \
		CONFIG_PRPL_DEVELOPMENT_BUILD CONFIG_PRPL_CONFIGURATION_DEVELOPMENT \
		CONFIG_PRPLOS_SERIAL_CONSOLE_ROOT_SHELL CONFIG_SAH_AMX_FCGI_SESSION_DUMMY \
		CONFIG_OBUSPA_CDROUTER_TEST_CONTROLLER; do
		if grep -q "^${opt}=y" "${buildinfo}"; then
			fail "${opt}=y in ${buildinfo##*/}"
		else
			pass "${opt} is not set"
		fi
	done
	if grep -q -E '^CONFIG_SAH_AMX_USERMANAGEMENT_DEFAULT_ADMIN_PASSWORD="[^"]+"' "${buildinfo}"; then
		fail "CONFIG_SAH_AMX_USERMANAGEMENT_DEFAULT_ADMIN_PASSWORD is set in ${buildinfo##*/}"
	else
		pass "no default admin password in ${buildinfo##*/}"
	fi
fi

exit ${failed}
