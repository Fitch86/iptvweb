#!/bin/sh
set -eu

BASE="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
if [ -d "$BASE/package/luci-app-iptvweb/files" ]; then
  FILES="$BASE/package/luci-app-iptvweb/files"
elif [ -d "$BASE/files" ]; then
  FILES="$BASE/files"
else
  echo "ERROR: files directory not found" >&2; exit 1
fi

[ "$(id -u)" = 0 ] || { echo "Run as root"; exit 1; }

# rev4.18: audio CGI uses Lua 5.1. OpenWrt 25.12 ships it as package "lua".
if ! command -v lua >/dev/null 2>&1; then
  command -v apk >/dev/null 2>&1 || { echo "ERROR: apk is required to install Lua 5.1" >&2; exit 1; }
  echo "Lua runtime not found; installing package lua..."
  apk add lua
fi
command -v lua >/dev/null 2>&1 || { echo "ERROR: Lua runtime still unavailable after installing package lua" >&2; exit 1; }

# Never clobber a live UCI config: rev4.2 overwrote custom M3U URLs.
if [ ! -f /etc/config/iptvweb ]; then
  cp -f "$FILES/etc/config/iptvweb" /etc/config/iptvweb
fi

mkdir -p /etc/uci-defaults /usr/bin /www/iptv /www/cgi-bin /etc/init.d \
  /usr/share/luci/menu.d /usr/share/rpcd/acl.d \
  /www/luci-static/resources/view /www/luci-static/resources/iptvweb /www/luci-static/resources/iptvweb/audio-worklet

# RC2.5 catch-up Scale support lives in the existing 4023 relay. Install the
# repository version and its procd init script together so the service is upgraded atomically.
[ -s "$BASE/iptv_relay.py" ] || { echo "ERROR: iptv_relay.py not found in repository root" >&2; exit 1; }
cp -f "$BASE/iptv_relay.py" /usr/bin/iptv_relay.py
chmod 0755 /usr/bin/iptv_relay.py
if [ -f "$BASE/iptv-relay.init" ]; then
  cp -f "$BASE/iptv-relay.init" /etc/init.d/iptv-relay
  chmod 0755 /etc/init.d/iptv-relay
  /etc/init.d/iptv-relay enable 2>/dev/null || true
fi

cp -f "$FILES/usr/bin/iptvweb-fetch" /usr/bin/iptvweb-fetch
cp -f "$FILES/www/iptv/index.html" /www/iptv/index.html
cp -f "$FILES/www/luci-static/resources/iptvweb/unicast-map.json" /www/luci-static/resources/iptvweb/unicast-map.json
cp -f "$FILES/www/cgi-bin/iptvweb-m3u" /www/cgi-bin/iptvweb-m3u
cp -f "$FILES/www/cgi-bin/iptvweb-epg" /www/cgi-bin/iptvweb-epg
cp -f "$FILES/www/cgi-bin/iptvweb-unicast-m3u" /www/cgi-bin/iptvweb-unicast-m3u
cp -f "$FILES/www/cgi-bin/iptvweb-unicast-epg" /www/cgi-bin/iptvweb-unicast-epg
cp -f "$FILES/www/cgi-bin/iptvweb-stream" /www/cgi-bin/iptvweb-stream
cp -f "$FILES/www/cgi-bin/iptvweb-audio" /www/cgi-bin/iptvweb-audio
cp -f "$FILES/www/cgi-bin/iptvweb-audio-probe" /www/cgi-bin/iptvweb-audio-probe
cp -f "$FILES/www/cgi-bin/iptvweb-audio-pes" /www/cgi-bin/iptvweb-audio-pes
cp -f "$FILES/usr/share/luci/menu.d/luci-app-iptvweb.json" /usr/share/luci/menu.d/luci-app-iptvweb.json
cp -f "$FILES/usr/share/rpcd/acl.d/luci-app-iptvweb.json" /usr/share/rpcd/acl.d/luci-app-iptvweb.json
cp -f "$FILES/www/luci-static/resources/view/iptvweb.js" /www/luci-static/resources/view/iptvweb.js
cp -f "$FILES/www/luci-static/resources/iptvweb/mpg123-decoder.min.js" /www/luci-static/resources/iptvweb/mpg123-decoder.min.js
cp -f "$FILES/www/luci-static/resources/iptvweb/audio-worklet/pcm-player-worklet.js" /www/luci-static/resources/iptvweb/audio-worklet/pcm-player-worklet.js

# Keep a working local mpegts.js across reinstalls. Only replace with the
# stub if no real copy exists yet; install then tries to download 1.8.2.
if [ ! -s /www/luci-static/resources/iptvweb/mpegts.min.js ] || \
   [ "$(wc -c < /www/luci-static/resources/iptvweb/mpegts.min.js)" -lt 100000 ]; then
  cp -f "$FILES/www/luci-static/resources/iptvweb/mpegts.min.js" /www/luci-static/resources/iptvweb/mpegts.min.js
fi

# Refresh LuCI server-side view/module caches so the newly installed unicast settings appear.
rm -f /tmp/luci-indexcache* /tmp/luci-modulecache* /tmp/luci-* 2>/dev/null || true

if command -v uci >/dev/null 2>&1; then
    uci -q set uhttpd.main.script_timeout='86400' || true
    uci -q commit uhttpd || true
fi

TMP="/tmp/mpegts.min.js.iptvweb"
URL1="https://cdn.jsdelivr.net/npm/mpegts.js@1.8.2/dist/mpegts.min.js"
URL2="https://unpkg.com/mpegts.js@1.8.2/dist/mpegts.min.js"
FETCHED=0
if command -v uclient-fetch >/dev/null 2>&1; then
    uclient-fetch -q -T 20 -O "$TMP" "$URL1" 2>/dev/null && FETCHED=1 || true
    [ "$FETCHED" = 1 ] || (uclient-fetch -q -T 20 -O "$TMP" "$URL2" 2>/dev/null && FETCHED=1 || true)
elif command -v wget >/dev/null 2>&1; then
    wget -q -T 20 -O "$TMP" "$URL1" && FETCHED=1 || true
    [ "$FETCHED" = 1 ] || (wget -q -T 20 -O "$TMP" "$URL2" && FETCHED=1 || true)
fi
if [ "$FETCHED" = 1 ] && [ -s "$TMP" ] && [ "$(wc -c < "$TMP")" -gt 100000 ] && grep -q 'mpegts' "$TMP" 2>/dev/null; then
    mv -f "$TMP" /www/luci-static/resources/iptvweb/mpegts.min.js
else
    rm -f "$TMP"
    if [ -s /www/luci-static/resources/iptvweb/mpegts.min.js ] && \
       [ "$(wc -c < /www/luci-static/resources/iptvweb/mpegts.min.js)" -gt 100000 ]; then
        echo "NOTE: could not refresh mpegts.js 1.8.2; keeping the existing local copy."
    else
        echo "ERROR: could not download mpegts.js 1.8.2. Router needs Internet access during installation." >&2
        exit 1
    fi
fi


# rev4.21.1: install the local mpg123-decoder WASM bundle. It decodes MPEG
# Layer I/II/III to PCM in the browser; no CDN request is made at runtime.
MPG_TMP="/tmp/mpg123-decoder.min.js.iptvweb"
MPG_URL1="https://cdn.jsdelivr.net/npm/mpg123-decoder@1.0.3/dist/mpg123-decoder.min.js"
MPG_URL2="https://unpkg.com/mpg123-decoder@1.0.3/dist/mpg123-decoder.min.js"
MPG_FETCHED=0
if command -v uclient-fetch >/dev/null 2>&1; then
    uclient-fetch -q -T 20 -O "$MPG_TMP" "$MPG_URL1" 2>/dev/null && MPG_FETCHED=1 || true
    [ "$MPG_FETCHED" = 1 ] || (uclient-fetch -q -T 20 -O "$MPG_TMP" "$MPG_URL2" 2>/dev/null && MPG_FETCHED=1 || true)
elif command -v wget >/dev/null 2>&1; then
    wget -q -T 20 -O "$MPG_TMP" "$MPG_URL1" && MPG_FETCHED=1 || true
    [ "$MPG_FETCHED" = 1 ] || (wget -q -T 20 -O "$MPG_TMP" "$MPG_URL2" && MPG_FETCHED=1 || true)
fi
if [ "$MPG_FETCHED" = 1 ] && [ -s "$MPG_TMP" ] && [ "$(wc -c < "$MPG_TMP")" -gt 50000 ] && grep -q 'MPEGDecoder' "$MPG_TMP" 2>/dev/null; then
    mv -f "$MPG_TMP" /www/luci-static/resources/iptvweb/mpg123-decoder.min.js
else
    rm -f "$MPG_TMP"
    if [ -s /www/luci-static/resources/iptvweb/mpg123-decoder.min.js ] && \
       [ "$(wc -c < /www/luci-static/resources/iptvweb/mpg123-decoder.min.js)" -gt 50000 ] && \
       grep -q 'MPEGDecoder' /www/luci-static/resources/iptvweb/mpg123-decoder.min.js 2>/dev/null; then
        echo "NOTE: could not refresh mpg123-decoder 1.0.3; keeping the existing local copy."
    else
        echo "ERROR: could not download mpg123-decoder 1.0.3. Router needs Internet access during installation." >&2
        exit 1
    fi
fi

chmod 0755 /usr/bin/iptvweb-fetch /www/cgi-bin/iptvweb-m3u /www/cgi-bin/iptvweb-epg /www/cgi-bin/iptvweb-unicast-m3u /www/cgi-bin/iptvweb-unicast-epg /www/cgi-bin/iptvweb-stream /www/cgi-bin/iptvweb-audio /www/cgi-bin/iptvweb-audio-probe /www/cgi-bin/iptvweb-audio-pes
[ -x /www/cgi-bin/iptvweb-stream ] || { echo "ERROR: iptvweb-stream was not installed" >&2; exit 1; }
[ -x /www/cgi-bin/iptvweb-m3u ] || { echo "ERROR: iptvweb-m3u was not installed" >&2; exit 1; }
[ -x /www/cgi-bin/iptvweb-epg ] || { echo "ERROR: iptvweb-epg was not installed" >&2; exit 1; }
[ -x /www/cgi-bin/iptvweb-unicast-m3u ] || { echo "ERROR: iptvweb-unicast-m3u was not installed" >&2; exit 1; }
[ -x /www/cgi-bin/iptvweb-unicast-epg ] || { echo "ERROR: iptvweb-unicast-epg was not installed" >&2; exit 1; }
[ -x /www/cgi-bin/iptvweb-audio ] || { echo "ERROR: iptvweb-audio was not installed" >&2; exit 1; }
[ -x /www/cgi-bin/iptvweb-audio-probe ] || { echo "ERROR: iptvweb-audio-probe was not installed" >&2; exit 1; }
[ -x /www/cgi-bin/iptvweb-audio-pes ] || { echo "ERROR: iptvweb-audio-pes was not installed" >&2; exit 1; }

/etc/init.d/rpcd restart 2>/dev/null || true
/etc/init.d/uhttpd restart 2>/dev/null || true
if [ -x /etc/init.d/iptv-relay ]; then
  /etc/init.d/iptv-relay restart 2>/dev/null || /etc/init.d/iptv-relay start 2>/dev/null || true
fi

echo
echo "Installed 0.2.2-rc2.5."
echo "LuCI: Services -> IPTV Web"
echo "Player: http://192.168.1.1/iptv/"
echo
echo "RC2.5: catch-up supports server-side 1x/2x using RTSP PLAY Scale; unsupported Scale falls back to 1x."
echo "      The installer updates /usr/bin/iptv_relay.py and restarts the existing 4023 relay service."
echo "      Live multicast on port 4022, Safari audio decoding and fullscreen behavior are unchanged."
echo "      Catch-up uses a single cancellable relay stream and is enabled only when a unicast RTSP address is available; live playback continues to use multicast. mpegts.js 1.8.2 and mpg123-decoder 1.0.3 are installed locally."
echo "Log out/in to LuCI and hard-refresh the browser (Ctrl+F5) after installing."