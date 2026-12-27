# 🦗 Bounce Proxy Switcher

**A system-wide proxy switcher for iOS 14, in the spirit of sing-box. Tap the cricket and your whole phone hops to a new IP.**

I made Bounce because iOS 14 never got a good one. sing-box and apps like it want iOS 15 or newer, and my old iPhone XR is
staying on 14.7.1. So here it is: every app goes through your own HTTP or SOCKS5 proxies, and a kill switch blocks
anything that tries to sneak around them.

Don't like the IP you landed on? Press volume up twice. New one. You don't even have to unlock the phone.

<p align="center"><img src="cricket.gif" width="300" alt="The cricket sleeps, wakes up, connects, hops to the next proxy, then backflips and goes back to sleep"></p>

![The Home, Proxies and Add proxies screens](screenshot.png)

*The addresses in these pictures are made up.*

## Will it work on my phone?

**Built and tested on an iPhone XR with iOS 14.7.1 and unc0ver.** That's the only phone it has met so far. It installs on any
iOS 14 version with a rootful jailbreak, so other phones have a fair shot. Rootless jailbreaks won't work.

**Did it crash on another iOS 14 version? [Open an issue](https://github.com/jaycomma/bounce/issues/new) and tell me.** Include:

- your iPhone model, exact iOS version and jailbreak
- what you tapped right before it went wrong
- the text from Settings > Report a problem. It leaves out addresses, site names, proxies and passwords. If the app won't open, run `bounce report` as root instead

Issues are public, so read the report before you post it.
If it works on your phone, I'd love to hear that too.

## What it does

- **Switching:** random, next, previous, the fastest of 10, a search list, favorites, on a timer, or automatically when a proxy stops answering
- **Volume buttons:** press volume up exactly twice for a random proxy, from any app or with the phone locked
- **Lists:** paste them, or add them from a file or a link. Bounce shows how many proxies it found, and which lines it can't read, before you add anything
- **Clash API:** control it from a computer with any Clash dashboard or the built-in web remote (off until you turn it on)
- **Sharing:** other devices on the Wi-Fi can use the phone as a password-protected proxy
- **Leak check:** records every packet leaving the phone for 12 seconds and says where it went
- **The cricket:** asleep when you're off, awake when you're protected, and it hops whenever your IP does
- **More:** DNS choice, blocked sites, live connections by app, speed tests, traffic graph

## Install

You bring the proxies, Bounce does the hopping.

1. Download the `.deb` from the [releases page](https://github.com/jaycomma/bounce/releases/latest) and install it with Filza, or `dpkg -i` as root.
2. Open Bounce, add a proxy list, and tap the cricket.

To undo everything, turn protection off and remove the package. Your lists stay in `/var/root/Library/Bounce` until you delete that folder. If the phone ever stays offline, run `bounce pf-off` as root.

## Proxy list formats

One proxy per line. You can mix formats in one list.

| Line | Meaning |
| --- | --- |
| `host:port` | no login |
| `host:port:user:pass` | with login |
| `user:pass@host:port` | with login |
| `user:pass:host:port` | with login |
| `host:port@user:pass` | with login |
| `http://user:pass@host:port` | HTTP |
| `https://user:pass@host:port` | HTTP over TLS |
| `socks5://user:pass@host:port` | SOCKS5 |
| `socks5://host:port:user:pass` | SOCKS5 |
| `socks5://host:port#Home` | shows up as "Home" |
| `# anything` | a comment, skipped |

- Lines without a type count as HTTP or SOCKS5, whichever you pick when you add the list.
- Commas or spaces instead of colons work too.
- A sing-box JSON file with `http` and `socks` outbounds works as well.

```
proxy.example.com:8080:myuser:mypassword
socks5://myuser:mypassword@203.0.113.10:1080#Amsterdam
```

## Limits

- After a restart nothing is protected until you jailbreak again.
- No UDP while it is on. Web pages fall back to TCP, but calls and some games won't work.
- No access to other devices on the Wi-Fi unless you allow it, and no Personal Hotspot.
- Not tested yet: cellular data, IPv6 networks, and the "Turn on after a restart" setting.

## How leaks are prevented

1. `pf` drops everything by default. Only the proxy servers, DHCP, and the services you allow (SSH, Clash API, shared proxy) get through.
2. The kernel setting `net.link.generic.system.enable_netagent` is kept at 0. Otherwise apps using Network.framework run on a
   user-space stack (Skywalk) that `pf` never sees, and an app that asks for Wi-Fi gets out directly. This was measured.
3. Connections opened before the service started stay on that stack, so the first "on" after a jailbreak restarts Wi-Fi once.
4. The order is firewall, tunnel, DNS. If the engine or the service stops, the firewall stays up.
5. The engine has no direct route out. Names are looked up at the proxy, or by your DNS server through the proxy.
6. While protection is on, the only direct lookup is your proxy company's own hostname, over encrypted DNS, when a list is turned on or the
   engine restarts. The leak check counts it separately, by the exact connection.

The IP and city on the Home screen come from ip-api.com. Bounce asks through the proxy while protection is on, and directly while it is off,
so you can compare the two. You can turn this off in Settings under "Look up IP and city".

## Command line

As root: `bounce on`, `off`, `status`, `random`, `next`, `previous`, `fastest`, `select <proxy>`, `groups`, `use <list id>`,
`import <name> <file> [socks5]`, `settings`, `set <key> <value>`, `leakcheck`, `sniff 20`, `connections`, `log`, `report`, `pf-off`.
Links for the Shortcuts app: `bounce://random`, `next`, `previous`, `fastest`, `on`.

## Parts

| On the phone | Source |
| --- | --- |
| `/Applications/Bounce.app` | `src/app` (Objective-C), `src/web` (web remote) |
| `/usr/local/bin/bounce`, root service and command line | `src/daemon` (Go) |
| `/usr/local/libexec/bounce-core`, the engine | sing-box 1.14.10 with `patches/` |
| `/var/root/Library/Bounce`, lists and settings, readable by root only | |

## Build

On Linux or WSL with Theos (its clang, `ldid` and an iOS 16.5 SDK), Go 1.26 and `fakeroot`: run `./release.sh`.
Paths are in `env.sh`. `leaktest/leaktest.m` runs 16 checks, most of them attempts to get around the proxy. Run it with protection off first to see the difference (`ROUTER=<router ip>`).

## License

GPL 3 or later, see `LICENSE` and `NOTICE`. The engine is a modified build of [sing-box](https://github.com/SagerNet/sing-box).
Bounce is not made, endorsed or supported by the sing-box project.
