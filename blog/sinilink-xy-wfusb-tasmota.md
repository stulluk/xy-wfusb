+++
title = "Sinilink XY-WFUSB USB switch module — flashing Tasmota over UART"
description = "UART wiring, esptool scripts, Blakadder template pitfalls, and curl-based configuration for the ESP8285 Sinilink XY-WFUSB relay."
tags = [
    "tasmota",
    "esp8266",
    "esp8285",
    "sinilink",
    "home-automation",
]
date = "2026-06-23"
categories = [
    "home-automation",
]
+++

# TL;DR:

I flashed **Tasmota 15.4** onto two **Sinilink XY-WFUSB** modules (ESP8285) using a **6-pin UART header**, fixed a classic **TX/RX swap** mistake, then automated GPIO/template setup with small shell scripts because the **web UI was painfully slow** and the **Blakadder template alone did not expose the relay toggle**.

All scripts and notes: [stulluk/xy-wfusb](https://github.com/stulluk/xy-wfusb)

# Introduction

The [Sinilink XY-WFUSB](https://templates.blakadder.com/sinilink_XY-WFUSB.html) is a compact Wi-Fi USB power switch — essentially a relay behind a USB socket, with a button and a few status LEDs. Inside is an **ESP8285** (ESP8266-class core with embedded flash).

I already run several **Neo/Tuya** wall plugs on **Tasmota 9.2.x** (programmed years ago with [tuya-convert](/blog/neo-tuya-tasmota/)). This Sinilink board is different: it exposes a **programming header**, so there is no OTA trick — you wire **3V3, GND, IO0, TX, RX** and use **esptool**.

Goal: local **ON/OFF** via button, web UI, and `curl`, without Tuya cloud — same spirit as the Neo plugs, but over UART.

![](/img/blog-images/sinilink-xy-wfusb-tasmota/xy-wfusb.jpg)

# Hardware: 6-pin header (RST not used)

On the board there is a **6-pin** programming header. I connected everything **except RST**:

| Pin | What I did |
|-----|------------|
| **3V3** | Module power — **3.3 V only** |
| **GND** | Common ground with USB-UART |
| **IO0** | Strapped to **GND** during flash (download mode) |
| **TX / RX** | **Crossed** with the adapter: adapter TX → board RX, adapter RX → board TX |
| **RST** | Left floating (not wired in my setup) |

**Important:** IO0-to-GND alone is not enough — you still need **3.3 V** on VCC. Without power, esptool will sit there forever with *No serial data received*.

## Flash programming wiring diagram

See the repo SVG (correct crossed TX/RX, 3V3, IO0 strap): [`docs/xy-wfusb-uart-flash-wiring.svg`](../docs/xy-wfusb-uart-flash-wiring.svg) — also embedded on the [drejo.com write-up](https://drejo.com/blog/sinilink-xy-wfusb-tasmota/).

# Problem-1: esptool cannot connect

First flash attempt failed. esptool sent sync bytes; **nothing came back** on RX.

Cause: **TX and RX were not crossed** — a mistake I have made more than once on ESP boards.

After swapping TX/RX, the same command worked immediately. esptool reported:

- Chip: **ESP8285N08**
- Flash: embedded, **1 MB**
- Parameters that worked: `dout`, `40m`

![](/img/blog-images/sinilink-xy-wfusb-tasmota/burning1.png)

![](/img/blog-images/sinilink-xy-wfusb-tasmota/burning2.png)

![](/img/blog-images/sinilink-xy-wfusb-tasmota/burning3.png)

## Solution to Problem-1: scripts in the repo

I put the repeatable flow under `flash/` in [stulluk/xy-wfusb](https://github.com/stulluk/xy-wfusb):

```bash
cd flash
./setup_env.sh          # local venv + esptool (no system packages)
./download_tasmota.sh   # official release tasmota.bin
./flash_xy_wfusb.sh /dev/serial-ws6   # your tty may differ
```

After flash: **remove IO0–GND strap**, power-cycle, join Wi-Fi from the Tasmota AP portal.

# Problem-1b: “Serial TX is broken” (minicom) — but esptool just worked

Later bring-up of another unit (custom **v1.5**) looked like a dead TX pin:

- Boot log at **115200** was fine (board → PC).
- **esptool** flash succeeded (PC → board in download mode).
- **minicom** typing `Status 2` + Enter did nothing — flow control Off, wiring continuity OK.

## Cause: CR vs LF

Tasmota’s serial console only completes a command on **`\n` (LF)**. **minicom** Enter usually sends only **`\r` (CR)**. Not a security feature — line-ending mismatch. **Ctrl+J** (LF) works; leftover CR-only attempts can yield weird `CMD: ss 2Status 2` / `Unknown` once LF finally arrives.

## Solution: picocom

```bash
picocom -b 115200 --omap crcrlf --echo /dev/serial-ws7
```

`--omap crcrlf` maps Enter to CR+LF; `--echo` enables local echo. Exit with Ctrl-A Ctrl-X. Then `Status 2` should print `CMD:` + `STATUS2` JSON.

# Problem-2: web UI almost unusable

Unit #1 joined my home SSID (**STEW-24**) and got DHCP (**192.168.1.169** in that session).

- **Ping** worked (sometimes jittery latency).
- The **main HTML page** often timed out or took tens of seconds.
- The lightweight **`/cm?cmnd=...` JSON API** was still reachable.

So I stopped relying on the browser for configuration and used **curl** and small shell scripts instead. This is normal on ESP8266-class hardware with the full Tasmota web UI — not a “wrong firmware version” issue.

# Custom firmware v1.4 — defaults without curl scripts

After bringing up several units with stock Tasmota + `apply_xy_wfusb_tasmota_api.sh`, I built a **custom Tasmota 15.4.0** image (`tasmota-build/user_config_override.h`, output **`xy-wfusb-custom-tasmota-v1.4.bin`**) so a **fresh UART flash + Wi‑Fi join** gives the full XY-WFUSB behaviour with **no post-flash GPIO script**.

## What is baked in (v1.4, CfgHolder 8289)

| Default | Value |
|---------|--------|
| Module / template | Generic 18, Blakadder XY-WFUSB JSON, **Led1 (288)** on GPIO14 |
| Runtime GPIO | Button1@4, Relay1@5, Led1@14, LedLink@16 |
| **SetOption73** | ON — button not wired directly to relay |
| **SetOption32** | 100 → **10 s** button hold |
| **Rule1** | Short press → `Power1 toggle`; 10 s hold → `WifiConfig 2` (AP portal); boot → `WifiConfig 4` |
| FriendlyName | `XY-WFUSB` until you rename per unit |
| Wi‑Fi SSID | **Not** baked — join from Tasmota AP |

Build in Docker (see [README](https://github.com/stulluk/xy-wfusb)):

```bash
cd tasmota-build && ./dockerbuild.sh && ./indockerbuild.sh
```

Flash:

```bash
cd flash && ERASE_BEFORE=1 ./flash_xy_wfusb.sh /dev/ttyUSB4
```

**Power tip:** UART **3.3 V** from a dongle is often **not enough for Wi‑Fi**. If the module never opens an AP after flash, strap IO0 off and power the **USB socket from mains** — then join Wi‑Fi from the portal.

## v1.4 fix: USER_BACKLOG order

Early custom builds (v1.0–v1.3) used:

```text
GPIO4 32; …; Module 18; SetOption73 1; Rule1 1
```

On **`Reset 4`**, Tasmota reloads firmware defaults: **`Module 18` cleared the GPIO roles** that had just been assigned. Rule1 and SetOption73 survived; **GPIO went back to `None`**.

**v1.4** runs **`Module 18` first**, then GPIO:

```text
Module 18; GPIO4 32; GPIO5 224; GPIO14 288; GPIO16 544; SetOption73 1; Rule1 1
```

Verified on **unit #4** (`192.168.1.238`, MAC `64:6c:00`): UART flash + Wi‑Fi only — **Power1, GPIO, Rule1, SetOption73** all correct without `apply_xy_wfusb_tasmota_api.sh`.

## OTA notes (ESP8285 1 MB)

OTA needs a **two-step** upgrade (minimal then full). Pitfalls we hit:

- OTA filenames with **extra dashes** break minimal URL derivation — use **`xywfusb.bin`** / **`xywfusb-minimal.bin.gz`**
- **`Upgrade 1`** must be sent with a **space**, not `Upgrade%201`
- Minimal and full builds must be the **same Tasmota version** (15.4.0)

---

# Problem-3: Blakadder template “applied” but no ON/OFF button

[Blakadder’s XY-WFUSB template](https://templates.blakadder.com/sinilink_XY-WFUSB.html) is the right GPIO map. I pasted the JSON via `Template { ... }` and set **Module 18 (Generic)**.

What went wrong:

- Reading back **`Template`** showed correct JSON.
- **`Gpio`** still looked like all **None**.
- **`Power1`** / **`State`** had **no POWER field** — the main web page showed **Generic** with **no toggle**.

The template was stored, but the **runtime GPIO map did not land** until I assigned pins explicitly:

- `GPIO4` → Button1 (32)
- `GPIO5` → Relay1 (224)
- `GPIO14` → green LED — see LED section below
- `GPIO16` → LedLink (544)

## Solution to Problem-3: `apply_xy_wfusb_tasmota_api.sh`

After the device has a LAN IP:

```bash
cd flash
./apply_xy_wfusb_tasmota_api.sh 192.168.1.169
```

The script pushes **Module 18**, the template JSON, explicit **GPIO** roles, and **Restart**, then prints **Template**, **Module**, **Gpio**, and **Power1** for a quick sanity check.

Remote control (works even when the web UI is slow):

```bash
curl -sS "http://192.168.1.169/cm?cmnd=Power1%20On"
curl -sS "http://192.168.1.169/cm?cmnd=Power1%20Off"
curl -sS "http://192.168.1.169/cm?cmnd=Power1%20Toggle"
```

# LED behaviour (blue vs green)

During script testing the LEDs did strange things — several **reboots** and **Power toggles** will do that.

After things settled:

| LED | Behaviour |
|-----|-----------|
| **Blue** (LedLink, GPIO16) | Blinks while **Wi-Fi is connecting**; **off** when associated |
| **Green** (GPIO14) | Stock Blakadder uses **inverted** `Led_i1` → green **on when relay OFF** |

I preferred **green on when output is ON**. That is **`Led1` (288)** on GPIO14 instead of **`Led_i1` (320)**. The apply script uses **288** in both the live GPIO command and the stored template.

There is also a **red** LED tied to the relay hardware; it is not configurable in Tasmota the same way.

# Friendly names for multiple units

Second board: same flash flow, new DHCP IP (**192.168.1.176**), label **XY-WFUSB2**:

```bash
./apply_xy_wfusb_tasmota_api.sh 192.168.1.176
./xy-wfusb-set-friendly-name.sh 192.168.1.176 XY-WFUSB2
```

Renaming is **cosmetic** — it does not break relay logic or MQTT **Topic** (still derived from MAC, e.g. `tasmota_64661D`).

![](/img/blog-images/sinilink-xy-wfusb-tasmota/xy-wfusb2.png)

# Tasmota 9.2 vs 15.4 — wrong rabbit hole

My older Neo plugs still show **Tasmota 9.2.0**. These Sinilink units run **15.4.0** on **ESP8285**.

That is **not** an incompatibility. **15.4 is appropriate** for this chip. Downgrading to 9.x would be a step backward without fixing the slow web UI or the template/GPIO quirk.

# Lab record (four units)

| Unit | MAC | IP (example) | Firmware | Friendly name |
|------|-----|--------------|----------|---------------|
| 1 | `C8:2B:96:64:64:FC` | `192.168.1.169` | custom v1.4 | `XY-WFUSB1` |
| 2 | `C8:2B:96:64:66:1D` | `192.168.1.176` | stock + API | `XY-WFUSB2` |
| 3 | `C8:2B:96:64:6A:F0` | `192.168.1.236` | custom v1.0 | `XY-WFUSB3` |
| 4 | `C8:2B:96:64:6C:00` | `192.168.1.238` | custom v1.4 | `XY-WFUSB4` |

# End-to-end flow (custom v1.4)

```
Wire header → IO0 strap → flash xy-wfusb-custom-tasmota-v1.4.bin
    → remove IO0 strap → USB mains power if needed → Wi‑Fi portal
    → xy-wfusb-set-friendly-name.sh <IP> XY-WFUSBn
    → verify button + curl Power1 (no apply script)
```

# End-to-end flow (legacy stock Tasmota)

```
Wire header (RST optional) → IO0 strap → 3V3 + GND → flash tasmota.bin
    → if sync fails: swap TX/RX
    → remove IO0 strap → Wi-Fi portal
    → apply_xy_wfusb_tasmota_api.sh <IP>
    → xy-wfusb-set-friendly-name.sh <IP> <LABEL>
    → verify button + curl Power1
```

# References

- [Blakadder — Sinilink XY-WFUSB](https://templates.blakadder.com/sinilink_XY-WFUSB.html)
- [Tasmota esptool docs](https://tasmota.github.io/docs/Esptool/)
- [GitHub — stulluk/xy-wfusb](https://github.com/stulluk/xy-wfusb) (scripts + README)
- My earlier Neo / tuya-convert write-up: [Wifi Programming Neo PowerPlugs with tasmota firmware](/blog/neo-tuya-tasmota/)
