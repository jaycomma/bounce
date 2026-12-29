# Bounce Proxy Switcher

Proxy switcher tweak for jailbroken iOS 14. It sends the whole phone through an HTTP or SOCKS5 proxy. Basically sing-box for phones that can't run sing-box.

The sing-box app needs iOS 15 and my XR is stuck on 14.7.1, so I wrote this. It runs a patched sing-box core as root, sends all TCP through a tun interface, and uses pf to drop anything that tries to go around it.

<p align="center"><img src="cricket.gif" width="270" alt="Turning Bounce on, switching proxy, turning it off"></p>

![Home, Proxies and Add proxies screens](screenshot.png)

(IPs in the screenshots are fake.)

## Compatibility

Tested on one phone: iPhone XR, iOS 14.7.1, unc0ver. It should install on any iOS 14 with a rootful jailbreak. Rootless isn't supported.

If it crashes on another iOS 14 version, [open an issue](https://github.com/jaycomma/bounce/issues/new) with your model, iOS version, jailbreak and the text from Settings > Report a problem (or `bounce report` as root). The report strips IPs, hostnames and logins, but skim it before you post it.

## Install

Get the `.deb` from [releases](https://github.com/jaycomma/bounce/releases/latest) and install it with Filza or `dpkg -i`. Open the app, add a proxy list, tap the cricket.

To uninstall, turn it off and remove the package. Your lists stay in `/var/root/Library/Bounce`. If you ever end up with no network, `bounce pf-off` as root removes the firewall rules.

## Features

- Next, previous, random, or fastest of 10
- Switch on a timer, or when the current proxy dies
- Double-press volume up for a random proxy, also from the lock screen
- Clash API and a web UI (off by default)
- Share the proxy with other devices on your Wi-Fi, with a password
- Leak check: captures outgoing packets for 12 seconds and lists where they went
- DNS server choice, blocklist, connections per app, speed tests

## Proxy formats

One per line, and you can mix them:

```
host:port
host:port:user:pass
user:pass@host:port
user:pass:host:port
host:port@user:pass
http://user:pass@host:port
https://user:pass@host:port
socks5://user:pass@host:port
socks5://host:port:user:pass
socks5://host:port#name
# comment
```

Lines without a scheme are HTTP or SOCKS5, you pick which when importing. Commas or spaces instead of colons work too, and so does sing-box JSON.

## Known issues

- No UDP. Browsers fall back to TCP, but calls and some games break.
- After a reboot nothing is protected until you re-jailbreak.
- No Personal Hotspot. LAN access is blocked unless you turn it on.
- Not tested: cellular, IPv6, turning on by itself after a reboot.

## How it works

- pf drops everything except the proxy servers, DHCP and whatever you enable (SSH, Clash API, sharing).
- pf alone isn't enough. Network.framework apps use a user-space stack (Skywalk) that pf never sees, so `net.link.generic.system.enable_netagent` is held at 0. Connections that were already open keep bypassing it, which is why the first start after a jailbreak restarts Wi-Fi.
- Startup order is firewall, tun, DNS. If the daemon or the core dies, the firewall rules stay.
- Hostnames are resolved by the proxy, or by your DNS server through the proxy.
- The only direct connection while it's on is a DoH lookup of the proxy server's own hostname, when a list loads or the core restarts.
- The IP and city on the home screen come from ip-api.com, through the proxy when on and directly when off. There's a switch for it in Settings.

## Command line

Run as root:

```
bounce on | off | status
bounce next | previous | random | fastest | select <proxy>
bounce groups | use <list id> | import <name> <file> [socks5]
bounce settings | set <key> <value>
bounce leakcheck | sniff 20 | connections | log | report | pf-off
```

URL scheme for Shortcuts: `bounce://random`, `next`, `previous`, `fastest`, `on`.

## Building

You need Linux or WSL with Theos (clang, `ldid`, iOS 16.5 SDK), Go 1.26 and `fakeroot`. Set your paths in `env.sh` and run `./release.sh`.

- `src/app`: the app (Objective-C)
- `src/web`: web UI
- `src/daemon`: root daemon and CLI (Go)
- `patches`: changes to sing-box 1.14.10
- `leaktest`: 16 checks, most of them attempts to get around the proxy. Set `ROUTER=<router ip>`, and run it with Bounce off first for a baseline.

## License

GPL-3.0-or-later, see `LICENSE` and `NOTICE`. The core is a modified [sing-box](https://github.com/SagerNet/sing-box). This project isn't made or endorsed by the sing-box project.
