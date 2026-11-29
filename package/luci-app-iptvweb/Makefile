include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-iptvweb
PKG_VERSION:=0.3.0
PKG_RELEASE:=3

PKG_LICENSE:=MIT
PKG_MAINTAINER:=OpenWrt IPTV Web contributors

include $(INCLUDE_DIR)/package.mk

define Package/luci-app-iptvweb
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=Applications
  TITLE:=IPTV Web Player
  DEPENDS:=+uhttpd +luci-base +lua +python3-light +python3-urllib +python3-ssl
  CONFFILES:=/etc/config/iptvweb
endef


define Package/luci-app-iptvweb/preinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
rm -f /tmp/iptvweb-epg-url.upgrade
# Force LuCI to reload the updated view containing unicast source settings.
rm -f /tmp/luci-indexcache* /tmp/luci-modulecache* /tmp/luci-* 2>/dev/null || true
if [ -f /etc/config/iptvweb ] && command -v uci >/dev/null 2>&1; then
	uci -q get iptvweb.main.epg_url > /tmp/iptvweb-epg-url.upgrade
fi
exit 0
endef

define Package/luci-app-iptvweb/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
if [ -s /tmp/iptvweb-epg-url.upgrade ]; then
	old_url="$$(cat /tmp/iptvweb-epg-url.upgrade)"
	if [ -n "$$old_url" ]; then
		if [ "$$old_url" = "https://myepg.org/EPG/Zhejiang_Multicast.xml.gz" ]; then
			uci -q set iptvweb.main.epg_url='https://epg.zsdc.eu.org/t.xml.gz'
		else
			uci -q set "iptvweb.main.epg_url=$$old_url"
		fi
		uci -q commit iptvweb
	fi
	rm -f /tmp/iptvweb-epg-url.upgrade
fi

# Preserve existing user configuration while adding proxy defaults on upgrade.
if command -v uci >/dev/null 2>&1; then
	uci -q get iptvweb.proxy >/dev/null 2>&1 || uci set iptvweb.proxy='proxy'
	uci -q get iptvweb.proxy.enabled >/dev/null 2>&1 || uci set iptvweb.proxy.enabled='1'
	uci -q get iptvweb.proxy.listen_addr >/dev/null 2>&1 || uci set iptvweb.proxy.listen_addr='0.0.0.0'
	uci -q get iptvweb.proxy.port >/dev/null 2>&1 || uci set iptvweb.proxy.port='3001'
	uci -q get iptvweb.proxy.max_connections >/dev/null 2>&1 || uci set iptvweb.proxy.max_connections='2'
	uci -q commit iptvweb
	/etc/init.d/iptvweb-proxy enable 2>/dev/null || true
	/etc/init.d/iptvweb-proxy restart 2>/dev/null || true
fi
exit 0
endef
define Package/luci-app-iptvweb/description
Lightweight LuCI-configured IPTV web player using M3U and udpxy.
endef

define Build/Compile
endef

define Package/luci-app-iptvweb/install
	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_CONF) ./files/etc/config/iptvweb $(1)/etc/config/iptvweb

	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./files/etc/uci-defaults/99-iptvweb $(1)/etc/uci-defaults/99-iptvweb

	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/etc/init.d/iptvweb-proxy $(1)/etc/init.d/iptvweb-proxy

	$(INSTALL_DIR) $(1)/usr/sbin
	$(INSTALL_BIN) ./files/usr/sbin/iptvweb-proxy-server $(1)/usr/sbin/iptvweb-proxy-server

	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) ./files/usr/bin/iptvweb-fetch $(1)/usr/bin/iptvweb-fetch

	$(INSTALL_DIR) $(1)/www/cgi-bin
	$(INSTALL_BIN) ./files/www/cgi-bin/iptvweb-m3u $(1)/www/cgi-bin/iptvweb-m3u
	$(INSTALL_BIN) ./files/www/cgi-bin/iptvweb-epg $(1)/www/cgi-bin/iptvweb-epg
	$(INSTALL_BIN) ./files/www/cgi-bin/iptvweb-unicast-m3u $(1)/www/cgi-bin/iptvweb-unicast-m3u
	$(INSTALL_BIN) ./files/www/cgi-bin/iptvweb-unicast-epg $(1)/www/cgi-bin/iptvweb-unicast-epg
	$(INSTALL_BIN) ./files/www/cgi-bin/iptvweb-stream $(1)/www/cgi-bin/iptvweb-stream
	$(INSTALL_BIN) ./files/www/cgi-bin/iptvweb-proxy $(1)/www/cgi-bin/iptvweb-proxy
	$(INSTALL_BIN) ./files/www/cgi-bin/iptvweb-audio $(1)/www/cgi-bin/iptvweb-audio
	$(INSTALL_BIN) ./files/www/cgi-bin/iptvweb-audio-probe $(1)/www/cgi-bin/iptvweb-audio-probe
	$(INSTALL_BIN) ./files/www/cgi-bin/iptvweb-audio-pes $(1)/www/cgi-bin/iptvweb-audio-pes

	$(INSTALL_DIR) $(1)/www/iptv
	$(INSTALL_DATA) ./files/www/iptv/index.html $(1)/www/iptv/index.html

	$(INSTALL_DIR) $(1)/usr/share/luci/menu.d
	$(INSTALL_DATA) ./files/usr/share/luci/menu.d/luci-app-iptvweb.json $(1)/usr/share/luci/menu.d/luci-app-iptvweb.json

	$(INSTALL_DIR) $(1)/usr/share/rpcd/acl.d
	$(INSTALL_DATA) ./files/usr/share/rpcd/acl.d/luci-app-iptvweb.json $(1)/usr/share/rpcd/acl.d/luci-app-iptvweb.json

	$(INSTALL_DIR) $(1)/www/luci-static/resources/view
	$(INSTALL_DATA) ./files/www/luci-static/resources/view/iptvweb.js $(1)/www/luci-static/resources/view/iptvweb.js

	$(INSTALL_DIR) $(1)/www/luci-static/resources/iptvweb
	$(INSTALL_DATA) ./files/www/luci-static/resources/iptvweb/mpegts.min.js $(1)/www/luci-static/resources/iptvweb/mpegts.min.js
	$(INSTALL_DATA) ./files/www/luci-static/resources/iptvweb/mpg123-decoder.min.js $(1)/www/luci-static/resources/iptvweb/mpg123-decoder.min.js
	$(INSTALL_DATA) ./files/www/luci-static/resources/iptvweb/unicast-map.json $(1)/www/luci-static/resources/iptvweb/unicast-map.json
	$(INSTALL_DIR) $(1)/www/luci-static/resources/iptvweb/audio-worklet
	$(INSTALL_DATA) ./files/www/luci-static/resources/iptvweb/audio-worklet/pcm-player-worklet.js $(1)/www/luci-static/resources/iptvweb/audio-worklet/pcm-player-worklet.js
endef

$(eval $(call BuildPackage,luci-app-iptvweb))