# IPTVWeb 0.3.0 HTTP(S) Proxy

The 0.3.0 branch provides a persistent LAN HTTP proxy service on port 3001 by
default. The existing CGI endpoint remains available for compatibility. This
work does not modify the RC2.5 player in `main` or the existing RTSP relay.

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

Endpoints:

- `http://192.168.1.1:3001/health` — service health
- `http://192.168.1.1:3001/proxy?url=<URL-encoded-http-or-https-URL>` — proxy

Use `localhost` only from a process running on the router itself. From an iPad,
PC, or other LAN client, use the router's LAN address, such as
`192.168.1.1:3001`.

Example HLS URL supplied for the initial integration test:

```sh
curl 'http://192.168.1.1:3001/proxy?url=http%3A%2F%2F124.165.251.82%3A85%2Ftsfile%2Flive%2F0012_1.m3u8%3Fkey%3Dtxiptv%26playlive%3D1%26authid%3D0'
```

The returned playlist's segment, child-playlist, map and key URI references
are rewritten to `/proxy?url=...` on the same origin and port 3001. Therefore
subsequent HLS requests remain on port 3001 as well. The service streams media
bodies in chunks and forwards valid browser Range requests.

## Compatibility CGI endpoint

The original endpoint is retained:

```
/cgi-bin/iptvweb-proxy?url=<URL-encoded-http-or-https-URL>
```

Its existing playlist rewriting continues to use the CGI path. New clients
should use the persistent service endpoint.

## Security boundary

- Requests are accepted only from private or loopback client addresses.
- Upstream schemes are restricted to HTTP and HTTPS.
- URL credentials, localhost names, private, loopback, link-local, multicast,
  reserved and unspecified destination addresses are rejected.
- DNS answers are validated and the selected public IP is pinned for the
  outbound connection; redirects are revalidated and pinned independently.
- System TLS certificate and hostname verification remain enabled.
- Environment proxy settings are ignored; user-supplied Cookie, Host and
  proxy-auth headers are not forwarded.
- At most two upstream proxy streams run concurrently by default.

This intentionally blocks private/LAN upstreams, including some ISP IPTV
endpoints. A narrowly scoped allowlist can be designed later if private
upstream support is required; do not disable destination validation globally.

## Runtime dependencies

The package declares `python3-light`, `python3-urllib` and `python3-ssl`.
The system CA bundle must be installed for HTTPS validation.

## Manual smoke tests

After installing the package on the router:

1. Check `curl http://192.168.1.1:3001/health`.
2. Fetch the example HLS URL above. Confirm the playlist contains only
   `/proxy?url=...` references and no `/cgi-bin/iptvweb-proxy` references.
3. Request one returned TS segment through port 3001 and confirm continuous
   bytes; repeat with a Range request and check the upstream 206/Content-Range.
4. Test an HTTP redirect to a public host, then to a private IP; the latter
   must be rejected.
5. Try loopback/private upstream destinations and a non-LAN client; both must
   be denied.
6. Open two streams, then a third; the third should receive HTTP 503 until a
   slot becomes free.
7. Stop a client during a TS stream and confirm its upstream connection closes.

These are test instructions, not claims that the package has already been
built or exercised on an MT6000. Router installation and live-stream validation
remain pending.
