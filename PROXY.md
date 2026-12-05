# IPTVWeb 0.3.0 HTTP(S) Proxy

The 0.3.0 branch provides a persistent LAN HTTP proxy service on port 3001 by
default. It includes a compatibility API for TVCors-Proxy / iptvNT. The existing
`/proxy` endpoint and CGI endpoint remain available. This work does not modify
the RC2.5 player in `main` or the existing RTSP relay.

## Persistent service

Default configuration in `/etc/config/iptvweb`:

```uci
config proxy 'proxy'
    option enabled '1'
    option listen_addr '0.0.0.0'
    option port '3001'
    option max_connections '2'
```

The service is managed by procd and starts at boot. After changing settings,
restart it with:

```sh
uci set iptvweb.proxy.port='3001'
uci commit iptvweb
/etc/init.d/iptvweb-proxy restart
```

Set `enabled` to `0` to disable the service. The listen address and port can
be changed; the connection limit is clamped to 1–8 and defaults to two active
upstream streams.

## TVCors-Proxy compatible API

All endpoints use the same configured service port (3001 by default), accept
LAN/loopback clients, support GET and HEAD, and return permissive CORS headers.
OPTIONS preflight returns HTTP 204. The default upstream User-Agent is
`AptvPlayer/1.4.10`; pass `ua` to override it.

| Endpoint | Purpose |
| --- | --- |
| `/api/proxy/m3u8?url=<encoded-url>&ua=<ua>` | Fetch an HLS playlist and rewrite variant playlists, media segments, keys and maps to this proxy |
| `/api/proxy/segment?url=<encoded-url>&ua=<ua>` | Stream a media segment; valid Range requests are forwarded |
| `/api/proxy/key?url=<encoded-url>&ua=<ua>` | Fetch an HLS encryption key |
| `/api/proxy/logo?url=<encoded-url>&ua=<ua>` | Fetch a channel logo/image |
| `/api/proxy/m3u?url=<encoded-url>&ua=<ua>` | Return TVCors-style JSON wrapper with `payload`, `contentType`, `isM3U`, and final `url` |

Example:

```sh
curl 'http://192.168.1.1:3001/api/proxy/m3u8?url=https%3A%2F%2Fexample.com%2Fmaster.m3u8'
curl -i -X OPTIONS 'http://192.168.1.1:3001/api/proxy/segment?url=https%3A%2F%2Fexample.com%2Fseg.ts' \
  -H 'Origin: http://192.168.1.10' -H 'Access-Control-Request-Method: GET'
```

The HLS rewriter classifies key/session-key URIs as `key`, child playlists
(including `EXT-X-MEDIA` and variant playlist references) as `m3u8`, and media
segments/map URIs as `segment`. Relative and absolute upstream references are
resolved against the final playlist URL. By default, every rewritten URI points
back to the same IPTVWeb service and port. The optional `allowCORS=true`
parameter leaves resolved HLS resource URLs direct, matching the TVCors option
for sources that can be fetched directly with CORS.

The `/api/proxy/m3u` endpoint intentionally does not rewrite playlist contents;
it wraps the original M3U text in JSON, matching TVCors-Proxy's contract.

## IPTVWeb legacy endpoints

The persistent service retains:

- `/health` — JSON health check
- `/proxy?url=<URL-encoded-http-or-https-URL>` — original IPTVWeb proxy path
- `/cgi-bin/iptvweb-proxy?url=<URL-encoded-http-or-https-URL>` — original CGI path

The legacy persistent `/proxy` endpoint keeps its existing playlist rewrite
behavior, so existing tests and clients do not need to change.

## Security boundary

- Requests are accepted only from private or loopback client addresses.
- Upstream schemes are restricted to HTTP and HTTPS.
- URL credentials, localhost names, and private, loopback, link-local, multicast,
  reserved and unspecified destinations are rejected, except for the narrow
  local 4022/4023 HTTP stream allowlist described below.
- DNS answers are validated and the selected public IP is pinned for the
  outbound connection; redirects are revalidated and pinned independently.
- System TLS certificate and hostname verification remain enabled.
- Environment proxy settings are ignored; user-supplied Host and proxy-auth
  headers are not forwarded.
- At most two upstream proxy streams run concurrently by default.

### Local IPTVWeb stream upstreams

A narrow exception is enabled for this router's own HTTP stream endpoints:

- `http://<router-LAN-IP>:4022/udp/<multicast-address>:<port>` — udpxy multicast-to-HTTP transport.
- `http://<router-LAN-IP>:4023/stream?url=<encoded-rtsp-url>` — the existing IPTVWeb RTSP relay.

The configured LAN address is read from `network.lan.ipaddr`. The proxy
canonicalizes an accepted local URL to `127.0.0.1` and pins that loopback
destination. Only HTTP, ports 4022/4023, and the respective `/udp/` or `/stream`
paths are accepted. Other private addresses, ports, and paths remain blocked.
The RTSP URL inside the 4023 query is passed to the existing relay; this proxy
does not implement RTSP or UDP itself and does not change either stream service.

The TVCors-compatible `/api/proxy/m3u` response intentionally preserves the
source M3U text. The IPTV client must request channel playback through
`/api/proxy/segment?url=<encoded-channel-url>` for these local streams;
the proxy then fetches 4022/4023 internally. This keeps the TVCors M3U contract
unchanged while routing media bytes through port 3001.

All other private/LAN upstream destinations remain blocked. Do not disable
destination validation globally.

## Runtime dependencies

The package declares `python3-light`, `python3-urllib` and `python3-ssl`.
The system CA bundle must be installed for HTTPS validation.

## Manual smoke tests

After installing the package on the router:

1. Check `curl http://192.168.1.1:3001/health`.
2. Fetch an HLS master playlist through `/api/proxy/m3u8`; confirm variant
   playlists use `/api/proxy/m3u8`, segments/maps use `/api/proxy/segment`,
   and encryption keys use `/api/proxy/key`.
3. Request one TS segment and one key; compare response bytes/lengths with the
   upstream resources. Repeat a segment request with Range and verify 206 and
   Content-Range when supported upstream.
4. Fetch an M3U through `/api/proxy/m3u`; verify JSON contains all four fields
   and `payload` preserves the source M3U text.
5. Send OPTIONS to each API route and verify HTTP 204 and CORS headers.
6. Test a public redirect, then a redirect to a private IP; the latter must be
   rejected.
7. Verify `/api/proxy/segment` with an actual 4022 `/udp/` URL and an
   actual 4023 `/stream` URL; confirm TS bytes are returned through port 3001.
8. Try unrelated private upstream addresses, unapproved ports/paths, and a
   non-LAN client; all must be denied.
9. Open two streams, then a third; the third should receive HTTP 503 until a
   slot becomes free.

These are test instructions, not claims that the package has already been
built or exercised on an MT6000. Router installation and iptvNT playback
validation remain pending.
