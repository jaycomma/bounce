# 🦗 Bounce Proxy Switcher

**A system-wide proxy switcher for iOS 14, in the spirit of sing-box. Tap the cricket and your whole phone hops to a new IP.**

I made Bounce because iOS 14 never got a good one. sing-box and apps like it want iOS 15 or newer, and my old iPhone XR is
staying on 14.7.1. So here it is: every app goes through your own HTTP or SOCKS5 proxies, and a kill switch blocks
anything that tries to sneak around them.

Don't like the IP you landed on? Press volume up twice. New one. You don't even have to unlock the phone.

![The Home and Settings screens](screenshot.png)

## Will it work on my phone?

**Built and tested on an iPhone XR with iOS 14.7.1 and unc0ver.** That's the only phone it has met so far. It installs on any
iOS 14 version with a rootful jailbreak, so other phones have a fair shot. Rootless jailbreaks won't work.

**Did it crash on another iOS 14 version? [Open an issue](https://github.com/jaycomma/bounce/issues/new) and tell me.** Include:

- your iPhone model, exact iOS version and jailbreak
- what you tapped right before it went wrong
- what the Activity screen shows under History and Engine, or the output of `bounce log` as root

Issues are public, so take proxy addresses, passwords and anything else private out of the log first.
If it works on your phone, I'd love to hear that too.

## What it does

- **Switching:** random, next, previous, the fastest of 10, a search list, favorites, on a timer, or automatically when a proxy stops answering
- **Volume buttons:** press volume up exactly twice for a random proxy, from any app or with the phone locked
- **Lists:** add from a file, a link or the clipboard. Reads `host:port`, `host:port:user:pass`, `user:pass@host:port`, `http://`, `socks5://` and sing-box JSON
- **Clash API:** control it from a computer with any Clash dashboard or the built-in web remote (off until you turn it on)
- **Sharing:** other devices on the Wi-Fi can use the phone as a password-protected proxy
- **Leak check:** records every packet leaving the phone for 12 seconds and says where it went
- **More:** DNS choice, blocked sites, live connections by app, speed tests, traffic graph

## Install

You bring the proxies, Bounce does the hopping.

1. Download the `.deb` from the [releases page](https://github.com/jaycomma/bounce/releases/latest) and install it with Filza, or `dpkg -i` as root.
2. Open Bounce, add a proxy list, and tap the cricket.

To undo everything, turn protection off and remove the package. Your lists stay in `/var/root/Library/Bounce` until you delete that folder. If the phone ever stays offline, run `bounce pf-off` as root.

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
6. The only direct lookup is your proxy company's own hostname, over encrypted DNS, when a list is turned on.

## Command line

As root: `bounce on`, `off`, `status`, `random`, `next`, `previous`, `fastest`, `select <proxy>`, `groups`, `use <list id>`,
`import <name> <file>`, `settings`, `set <key> <value>`, `leakcheck`, `sniff 20`, `connections`, `log`, `pf-off`.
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
