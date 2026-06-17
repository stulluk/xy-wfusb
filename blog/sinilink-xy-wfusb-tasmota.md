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
date = "2026-06-17"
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

# Problem-2: web UI almost unusable

Unit #1 joined my home SSID (**STEW-24**) and got DHCP (**192.168.1.169** in that session).

- **Ping** worked (sometimes jittery latency).
- The **main HTML page** often timed out or took tens of seconds.
- The lightweight **`/cm?cmnd=...` JSON API** was still reachable.

So I stopped relying on the browser for configuration and used **curl** and small shell scripts instead. This is normal on ESP8266-class hardware with the full Tasmota web UI — not a “wrong firmware version” issue.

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

# Lab record (two units)

| Unit | MAC (esptool) | DHCP IP (example) | Friendly name |
|------|---------------|-------------------|---------------|
| 1 | `C8:2B:96:64:64:FC` | `192.168.1.169` | `XY-WFUSB1` |
| 2 | `C8:2B:96:64:66:1D` | `192.168.1.176` | `XY-WFUSB2` |

# End-to-end flow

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
