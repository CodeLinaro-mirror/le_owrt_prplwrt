# SPDX-FileCopyrightText: Copyright (c) 2026 Consult Red
# SPDX-License-Identifier: GPL-2.0-only

include $(TOPDIR)/rules.mk

PKG_NAME:=tr181-security-cabundle
PKG_RELEASE:=1
PKG_LICENSE:=GPL-2.0-only

PKG_HOST_ONLY:=1

include $(INCLUDE_DIR)/package.mk
include $(INCLUDE_DIR)/host-build.mk

define Package/tr181-security-cabundle
  SECTION:=base
  CATEGORY:=Base system
  TITLE:=Build-time Device.Security.CABundle generator
  BUILDONLY:=1
endef

define Package/tr181-security-cabundle/description
 Build host helper for packages that install CA certificates. It creates the
 bundle file, the certificate hash links and the tr181-security ODL file of a
 Device.Security.CABundle instance. Packages call it with CABundle/Install
 from include/cabundle.mk.
endef

define Host/Configure
endef

define Host/Compile
	cd $(HOST_BUILD_DIR) && python3 -m unittest discover -s tests
endef

define Host/Install
	$(INSTALL_DIR) $(1)/bin
	$(INSTALL_BIN) $(HOST_BUILD_DIR)/tr181-security-cabundle $(1)/bin/
endef

define Host/Uninstall
	$(RM) $(1)/bin/tr181-security-cabundle
endef

$(eval $(call HostBuild))
$(eval $(call BuildPackage,tr181-security-cabundle))
