# SPDX-FileCopyrightText: Copyright (c) 2026 Consult Red
# SPDX-License-Identifier: GPL-2.0-only
#
# Device.Security.CABundle instances from package-installed CA certificates.
#
# A package that installs CA certificates includes this file after package.mk
# and calls CABundle/Install in its Package/<name>/install, after copying the
# certificates:
#
#   $(call CABundle/Install,<install dir>,<name>,<bundle dir>,<order>[,<bundle file>])
#
#   <install dir>  $(1) of Package/<name>/install
#   <name>         bundle name, Device.Security.CABundle.<name>.
#   <bundle dir>   directory of the certificates on the device
#   <order>        two digits; defaults.d files load in name order
#   <bundle file>  optional: an existing bundle file on the device, installed
#                  by another package; without it <bundle dir>/ca-certificate.crt
#                  is created
#
# The certificate hash links and
# /etc/amx/tr181-security/defaults.d/<order>_<name>.odl are created in the
# package, so the bundle is added, removed and upgraded with it.

PKG_BUILD_DEPENDS += tr181-security-cabundle/host

define CABundle/Install
	$(STAGING_DIR_HOSTPKG)/bin/tr181-security-cabundle \
		--root "$(strip $(1))" --name "$(strip $(2))" --dir "$(strip $(3))" \
		--order "$(strip $(4))" $(if $(strip $(5)),--file "$(strip $(5))")
endef
