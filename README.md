# Sinilink XY-WFUSB — Tasmota bring-up and troubleshooting

**GitHub:** [stulluk/xy-wfusb](https://github.com/stulluk/xy-wfusb)  
**Blog write-up (Hugo):** `blog/sinilink-xy-wfusb-tasmota.md` (also on [drejo.com](https://drejo.com) when published)

This repository documents how we flashed **Tasmota** onto the **Sinilink XY-WFUSB** (ESP8285-based USB switch module) to replace the stock Wi-Fi firmware, and how we fixed the issues we hit. Use it as a checklist when you repeat the same flow on a second (or further) unit.

**Hardware / template reference:** [Blakadder — Sinilink XY-WFUSB](https://templates.blakadder.com/sinilink_XY-WFUSB.html)

---

## 1. Hardware: 6-pin programming header

On the board’s **6-pin header** we used the following (RST left unconnected in our build):

| Pin | Notes |
|-----|--------|
| **3V3** | Module power — **3.3 V only** (do not feed 5 V directly to the ESP). |
| **GND** | Common ground with the USB–UART adapter. |
| **IO0** | Strap to **GND during programming** to enter UART download mode. |
| **TX / RX** | **Cross** with the adapter: adapter **TX →** board **RX**, adapter **RX →** board **TX**. |
| **RST** | **Not wired** for this exercise (optional manual reset before flash). |

Wiring diagram (correct vs straight-through mistake): [`docs/xy-wfusb-uart-flash-wiring.svg`](docs/xy-wfusb-uart-flash-wiring.svg).

**Summary:** All pins except RST were connected; IO0 shares the flash strap wire to GND.

---

## 2. Host setup (`flash/` directory)

Scripts in this project:

| File | Purpose |
|------|---------|
| `flash/setup_env.sh` | Creates a local Python venv and installs **esptool**. |
| `flash/download_tasmota.sh` | Downloads `tasmota.bin` from the official release channel ([OTA release](https://ota.tasmota.com/tasmota/release/tasmota.bin)). |
| `flash/flash_xy_wfusb.sh` | Writes firmware to the ESP8266/8285 (prefers **`xy-wfusb-custom-tasmota-v1.5.bin`** if present). |
| `CHANGELOG.md` | Per-version history of baked defaults (`CfgHolder`, Rule1, SetOptions). |
| `flash/apply_xy_wfusb_tasmota_api.sh` | **Legacy (stock firmware only):** HTTP API GPIO/template apply. **Not needed** with custom v1.4+ on fresh flash or `Reset 4`. |
| `flash/xy-wfusb-set-friendly-name.sh` | Sets per-unit **`FriendlyName1`**, **`DeviceName`**, and **`Hostname`** to the same label (e.g. `wfusb4`). MQTT **`Topic`** is not a command in this build. |

### Recommended: custom firmware (`xy-wfusb-custom-tasmota-v1.5.bin`)

Build (Docker, no host packages):

```bash
cd tasmota-build
./dockerbuild.sh          # once
./indockerbuild.sh        # produces ../flash/xy-wfusb-custom-tasmota-v1.5.bin
```

**Baked into firmware (Tasmota v15.4.0 base, `user_config_override.h`, CfgHolder **8290**):**

| Setting | Value |
|---------|--------|
| Module / template | Generic **USER_TEMPLATE** (Blakadder XY-WFUSB, **Led1** on GPIO14) |
| Runtime GPIO | Button1@4, Relay1@5, Led1@14, LedLink@16 via **`USER_BACKLOG`** on first boot / reset |
| **SetOption73** | **ON** — physical button decoupled from relay; Rule1 handles short press |
| **SetOption65** | **ON** — WiFi modem sleep disabled (USB-powered; snappier HTTP/API) |
| FriendlyName default | `XY-WFUSB` (rename per unit after join) |
| Button hold | **10 s** (`KEY_HOLD_TIME` 100) |
| Rule1 | Short press (`state=10`) → `Power1 toggle`; hold 10 s → `WifiConfig 2`; boot → `WifiConfig 4` |
| Wi‑Fi SSID | **Not baked** — join via Tasmota AP on first boot |

**v1.4 fix:** `USER_BACKLOG` order is **`Module 18` first**, then GPIO commands. Setting GPIO before `Module 18` caused pins to reset to `None` after `Reset 4` (v1.3 and earlier).

**v1.5:** `SetOption65 1` in `USER_BACKLOG`. Full version notes: **[CHANGELOG.md](CHANGELOG.md)**.

Flash + Wi‑Fi only (no `apply_xy_wfusb_tasmota_api.sh`):

```bash
cd flash
./setup_env.sh            # once
ERASE_BEFORE=1 ./flash_xy_wfusb.sh /dev/ttyUSB4   # example port
# Remove IO0 strap; power from USB mains if UART 3V3 is weak for Wi‑Fi
./xy-wfusb-set-friendly-name.sh <dhcp-ip> wfusb4
```

**OTA (ESP8285 1 MB):** two-step — host **`xywfusb-minimal.bin.gz`** then **`xywfusb.bin.gz`** (no dashes in filename; build minimal with `pio run -e tasmota-minimal`). Use **`Upgrade 1`** with a space, not `Upgrade%201`. Match minimal and full **Tasmota version** (15.4.0).

Stock `tasmota.bin` fallback: `BIN=./tasmota.bin ./flash_xy_wfusb.sh` after `./download_tasmota.sh` — then you still need **`apply_xy_wfusb_tasmota_api.sh`**.

### Firmware version history (custom build)

Full details: **[CHANGELOG.md](CHANGELOG.md)**.

| Version | CfgHolder | Notes |
|---------|-----------|--------|
| v1.0 | 8285 | USER_TEMPLATE + Rule1; GPIO needed API script |
| v1.1 | 8286 | Added USER_BACKLOG (GPIO order wrong for reset) |
| v1.2 | 8287 | Rule1 `state=10` toggle for SetOption73 button |
| v1.3 | 8288 | SetOption73 in USER_BACKLOG |
| v1.4 | 8289 | Module 18 before GPIO in USER_BACKLOG — Reset 4 without API script |
| **v1.5** | **8290** | **SetOption65 ON** (WiFi sleep off) in USER_BACKLOG |

Typical sequence (legacy stock firmware):

```bash
cd flash
./setup_env.sh
./download_tasmota.sh
./flash_xy_wfusb.sh /dev/serial-ws6
```

When flashing is finished: **remove the IO0–GND strap** and power-cycle for normal boot.

**Per-unit name:** `xy-wfusb-set-friendly-name.sh` sets `FriendlyName1`, `DeviceName`, and `Hostname` to one label such as `wfusb1` (no hyphen). `Hostname` is what DHCP announces; Pi-hole static `dhcp-host` must use the same label or DNS keeps the old name. This build has MQTT off, so `Topic` cannot be changed and stays the compiled MAC suffix. GPIO and relay logic are unchanged. Run the script after the device has a LAN IP.

---

## 3. First flash attempt — TX/RX reversal

The first **esptool** run failed to sync (symptom similar to **`No serial data received`**). Cause: **TX and RX were wired straight through instead of crossed**.

- Correct rule: **swap TX and RX** (cross connection).
- After fixing, the same script succeeded; esptool reported **ESP8285N08** (ESP8285 with internal flash).

**Note:** Actual device nodes vary (`ttyUSBx`, symbolic links such as `/dev/serial-ws6`); verify you are hitting the dongle wired to this board.

---

## 4. Wi‑Fi and a very slow web UI

We joined **STEW-24** from the captive portal flow and noted a DHCP address (session example **`192.168.1.169`**; each unit may differ).

Observations:

- **Ping** worked but latency was sometimes jittery.
- The heavy **home page (`/`)** was often **extremely slow** or timed out.
- The light **JSON command API** (`/cm?cmnd=...`) was usually reachable.

This is typical for ESP8266/8285 + full Tasmota web UI plus marginal Wi‑Fi. Prefer **Console** or **`curl` to `/cm`** for configuration when the browser hangs. Optional: **`WiFiSleep 0`** in the console (snappier response, slightly higher standby power).

---

## 5. Blakadder template — why it looked “unapplied”, and what we did

The [Blakadder template JSON](https://templates.blakadder.com/sinilink_XY-WFUSB.html) can be pushed with **`Template { ... }`**, and **`Module`** should be **Generic (`18`)**.

What we observed:

- Reading back **`Template`** showed the JSON we expected.
- **`State`** / **`Power1`** behaved as if **there was no relay** (no main-page ON/OFF control).
- **`Gpio`** could show **nothing but `None`** — the definition lived in NVS but the **runtime GPIO map never fully landed**.

**Fix:** Keep the stored template aligned, but also **assign pins explicitly via `Backlog`** (Blakadder-compatible roles):

- `GPIO4` → Button1 (**32**)
- `GPIO5` → Relay1 (**224**)
- `GPIO14` → green status LED (initial **`Led_i1`** **320**; we later preferred **`Led1`** **288** — section 6)
- `GPIO16` → LedLink (**544**)

Then **`Module 18`** and **`Restart`**.

Automated helper: **`flash/apply_xy_wfusb_tasmota_api.sh <device-ip>`**.

---

## 6. Green LED polarity (`Led1` vs `Led_i1`)

Stock Blakadder often maps **GPIO14** to **`Led_i1`** (inverted): the green LED is **lit when relay output is OFF**.

We wanted **output ON ⇒ green ON**. That maps to **`Led1` (288)** on GPIO14 and the matching entry in the template JSON (maintained inside `apply_xy_wfusb_tasmota_api.sh`).

If hardware wiring differs, flip between **`Led1`** and **`Led_i1`** until the behaviour matches expectation.

---

## 7. Remote control examples (`curl`)

Replace `IP` with your DHCP lease:

```bash
IP=192.168.1.169   # example — use your lease

curl -sS "http://${IP}/cm?cmnd=Power1%20On"
curl -sS "http://${IP}/cm?cmnd=Power1%20Off"
curl -sS "http://${IP}/cm?cmnd=Power1%20Toggle"
curl -sS "http://${IP}/cm?cmnd=Status%200"
curl -sS "http://${IP}/cm?cmnd=Gpio"
```

If web authentication is enabled, add credentials per your Tasmota security settings.

---

## 8. Second and further units — checklist and field log

Repeat the same wiring and script flow for every new board.

1. **Wires:** 3V3, GND, IO0→GND strap, **cross** TX/RX; RST optional.  
2. **`flash/`:** `setup_env.sh` (once per host), `download_tasmota.sh`, `flash_xy_wfusb.sh <port>`.  
3. Remove **IO0 strap**, power-cycle.  
4. Provision Wi‑Fi (e.g. join **STEW-24** or your lab SSID).  
5. Note the **new DHCP IP** (each module gets its own).  
6. Run **`./apply_xy_wfusb_tasmota_api.sh <IP>`** (fixes template + runtime GPIO in one shot).  
7. Run **`./xy-wfusb-set-friendly-name.sh <IP> <LABEL>`** (e.g. `wfusb2`, `wfusb3`). The label is also the DHCP hostname. Set the Pi-hole static hostname to the same label.  
8. Run the **verification** commands in section 11 (or trust the built-in checks in the two scripts).  
9. Confirm **physical button**, **web toggle**, and **`curl` Power1** on that IP.  
10. If the green LED polarity is wrong for your taste, flip **`Led1` / `Led_i1`** on GPIO14 (section 6).

**What we actually flashed and configured (lab record):**

| Unit | esptool MAC | DHCP IP (example) | Firmware | Web / `DeviceName` |
|------|-------------|-------------------|----------|---------------------|
| 1 | `C8:2B:96:64:64:FC` | `192.168.1.169` | custom v1.4 (OTA) | `XY-WFUSB1` |
| 2 | `C8:2B:96:64:66:1D` | `192.168.1.176` | stock + API script | `XY-WFUSB2` |
| 3 | `C8:2B:96:64:6A:F0` | `192.168.1.236` | custom v1.0 UART | `XY-WFUSB3` |
| 4 | `C8:2B:96:64:6C:00` | `192.168.1.238` | custom v1.4 UART | `XY-WFUSB4` |

Unit **#4** verified **without** `apply_xy_wfusb_tasmota_api.sh`: GPIO, Rule1, SetOption73/32, and Power1 worked immediately after UART flash + Wi‑Fi join.

The table above is the original flash log. Current names on this LAN (no hyphen), with Pi-hole static hostnames matching:

| Name | MAC | IP |
|------|-----|----|
| `wfusb1` | `C8:2B:96:64:64:FC` | `192.168.1.171` |
| `wfusb2` | `C8:2B:96:64:66:1D` | `192.168.1.172` |
| `wfusb3` | `C8:2B:96:64:6A:F0` | `192.168.1.173` |
| `wfusb4` | `C8:2B:96:64:6C:00` | `192.168.1.174` |
| `wfusb5` | `C8:2B:96:64:6D:60` | `192.168.1.175` |

**One-liner after Wi‑Fi (replace IP and label):**

```bash
cd flash
./apply_xy_wfusb_tasmota_api.sh 192.168.1.172
./xy-wfusb-set-friendly-name.sh 192.168.1.172 wfusb2
```

---

## 9. Version note (Tasmota 9.x vs 15.x)

Firmware used here is **Tasmota 15.4.x** and runs normally on **ESP8285**. Older sockets on **Tasmota 9.2.x** are unrelated “chip incompatibility” — **do not downgrade to 9.x for this hardware** unless you intentionally want legacy behaviour; modern Tasmota is the expected path.

---

## 10. High-level flow (text)

```
Wire header (RST optional) → IO0 strap → power → esptool flashes xy-wfusb-custom-tasmota-v1.5.bin
    → if sync fails: re-check crossed TX/RX
    → remove IO0 strap → power from USB mains if UART 3V3 is weak
    → Wi‑Fi setup (note DHCP IP)
    → xy-wfusb-set-friendly-name.sh <IP> <LABEL>
    → verify (section 11) — no apply script on v1.4+; SetOption65 ON on v1.5+
    → optional LED tweak (Led1 / Led_i1) if hardware differs
```

---

## 11. Verification commands

After `apply_xy_wfusb_tasmota_api.sh`, the script already prints **Template**, **Module**, **Gpio**, and **Power1**. After `xy-wfusb-set-friendly-name.sh`, it asserts **FriendlyName**, **DeviceName**, and **Hostname** from **`Status 0`** once the plug has rebooted.

Additional manual checks (same as used in bring-up):

```bash
IP=192.168.1.176   # your unit

curl -sS "http://${IP}/cm?cmnd=Power1%20On"
curl -sS "http://${IP}/cm?cmnd=Power1%20Off"
curl -sS "http://${IP}/cm?cmnd=State"
curl -sS "http://${IP}/cm?cmnd=Status%200"
```

**Expected signals for a healthy XY-WFUSB on this repo’s scripts:**

- **`Gpio`:** `GPIO4` Button1, `GPIO5` Relay1, `GPIO14` Led1 (288), `GPIO16` LedLink.  
- **`Module`:** `18` (“Generic”).  
- **`Power1` / `State`:** `POWER` field present; On/Off commands return JSON with matching state.  
- **`Status 0`:** `Module` **18**, `Hardware` **ESP8285N08**, `FriendlyName` / `DeviceName` / `Hostname` match the label you set.  
- MQTT **Topic** stays the compiled MAC suffix (e.g. `xy-wfusb_64661D`). `MQTT_USE` is false in this build, so the `Topic` command does not exist.

---

## 12. Repository status

Bring-up notes, flash tooling, GPIO/template automation, naming script, and the issues we hit (slow web UI, TX/RX, template vs runtime GPIO, LED polarity) are **documented above**. Use this README plus the `flash/` scripts to reproduce the same outcome on additional boards.

---

This write-up reflects a real bring-up; treat **IP addresses**, **labels**, **MAC addresses**, and **serial device names** as environment-specific examples unless you recreate the identical LAN and hardware batch.
