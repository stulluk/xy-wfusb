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

**Summary:** All pins except RST were connected; IO0 shares the flash strap wire to GND.

---

## 2. Host setup (`flash/` directory)

Scripts in this project:

| File | Purpose |
|------|---------|
| `flash/setup_env.sh` | Creates a local Python venv and installs **esptool**. |
| `flash/download_tasmota.sh` | Downloads `tasmota.bin` from the official release channel ([OTA release](https://ota.tasmota.com/tasmota/release/tasmota.bin)). |
| `flash/flash_xy_wfusb.sh` | Writes firmware to the ESP8266/8285 (prefers **`xy-wfusb-custom-tasmota-v1.0.bin`** if present). |
| `flash/apply_xy_wfusb_tasmota_api.sh` | **Legacy:** HTTP API GPIO/template apply (not needed with custom firmware). |
| `flash/xy-wfusb-set-friendly-name.sh` | Sets per-unit **`FriendlyName1`** / **`DeviceName`** (e.g. `XY-WFUSB3`). |

### Recommended: custom firmware (`xy-wfusb-custom-tasmota-v1.0.bin`)

Build (Docker, no host packages):

```bash
cd tasmota-build
./dockerbuild.sh          # once
./indockerbuild.sh        # produces ../flash/xy-wfusb-custom-tasmota-v1.0.bin
```

**Baked into firmware (Tasmota v15.4.0 base, `user_config_override.h`):**

| Setting | Value |
|---------|--------|
| Module / template | Generic **USER_TEMPLATE** (Blakadder XY-WFUSB, **Led1** on GPIO14) |
| GPIO | Button1@4, Relay1@5, Led1@14, LedLink@16 |
| FriendlyName default | `XY-WFUSB` |
| Button hold | **10 s** (`KEY_HOLD_TIME` 100) |
| Rule1 | Hold → `WifiConfig 2` (AP portal); boot → `WifiConfig 4` (retry) |
| Wi‑Fi SSID | **Not baked** — join via Tasmota AP on first boot |

Flash only (no `apply_xy_wfusb_tasmota_api.sh`):

```bash
cd flash
./setup_env.sh            # once
./flash_xy_wfusb.sh /dev/serial-ws6
./xy-wfusb-set-friendly-name.sh <dhcp-ip> XY-WFUSB3   # optional per-unit label
```

Stock `tasmota.bin` fallback: `BIN=./tasmota.bin ./flash_xy_wfusb.sh` after `./download_tasmota.sh`.

Typical sequence (legacy stock firmware):

```bash
cd flash
./setup_env.sh
./download_tasmota.sh
./flash_xy_wfusb.sh /dev/serial-ws6
```

When flashing is finished: **remove the IO0–GND strap** and power-cycle for normal boot.

**Display name (web UI title):** Renaming with `FriendlyName1` / `DeviceName` is **cosmetic** — it does not change GPIO, relay logic, or MQTT `Topic` unless you reconfigure those separately. Use `xy-wfusb-set-friendly-name.sh` after the device has a LAN IP.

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
7. Run **`./xy-wfusb-set-friendly-name.sh <IP> <LABEL>`** (e.g. `XY-WFUSB2`, `XY-WFUSB3`).  
8. Run the **verification** commands in section 11 (or trust the built-in checks in the two scripts).  
9. Confirm **physical button**, **web toggle**, and **`curl` Power1** on that IP.  
10. If the green LED polarity is wrong for your taste, flip **`Led1` / `Led_i1`** on GPIO14 (section 6).

**What we actually flashed and configured (lab record):**

| Unit | esptool MAC (example) | DHCP IP (example) | Web / `DeviceName` label |
|------|------------------------|-------------------|---------------------------|
| 1st | `C8:2B:96:64:64:FC` | `192.168.1.169` | `XY-WFUSB1` |
| 2nd | `C8:2B:96:64:66:1D` | `192.168.1.176` | `XY-WFUSB2` |

Second-unit flash used the **same** `tasmota.bin`, **same** `flash_xy_wfusb.sh` parameters (`1MB`, `dout`, `40m`), and the **same** `apply_xy_wfusb_tasmota_api.sh` payload; only the **IP** and **friendly name** differed.

**One-liner after Wi‑Fi (replace IP and label):**

```bash
cd flash
./apply_xy_wfusb_tasmota_api.sh 192.168.1.176
./xy-wfusb-set-friendly-name.sh 192.168.1.176 XY-WFUSB2
```

---

## 9. Version note (Tasmota 9.x vs 15.x)

Firmware used here is **Tasmota 15.4.x** and runs normally on **ESP8285**. Older sockets on **Tasmota 9.2.x** are unrelated “chip incompatibility” — **do not downgrade to 9.x for this hardware** unless you intentionally want legacy behaviour; modern Tasmota is the expected path.

---

## 10. High-level flow (text)

```
Wire header (RST optional) → IO0 strap → power → esptool flashes tasmota.bin
    → if sync fails: re-check crossed TX/RX
    → remove IO0 strap → Wi‑Fi setup (note DHCP IP)
    → apply_xy_wfusb_tasmota_api.sh <IP>
    → xy-wfusb-set-friendly-name.sh <IP> <LABEL>
    → verify (section 11)
    → optional LED tweak (Led1 / Led_i1)
```

---

## 11. Verification commands

After `apply_xy_wfusb_tasmota_api.sh`, the script already prints **Template**, **Module**, **Gpio**, and **Power1**. After `xy-wfusb-set-friendly-name.sh`, it asserts **FriendlyName** and **DeviceName** from **`Status 0`**.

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
- **`Status 0`:** `Module` **18**, `Hardware` **ESP8285N08**, `FriendlyName` / `DeviceName` match what you set.  
- MQTT **Topic** (e.g. `tasmota_64661D`) follows the suffix of the MAC; it is independent of the friendly name unless you change `Topic` on purpose.

---

## 12. Repository status

Bring-up notes, flash tooling, GPIO/template automation, naming script, and the issues we hit (slow web UI, TX/RX, template vs runtime GPIO, LED polarity) are **documented above**. Use this README plus the `flash/` scripts to reproduce the same outcome on additional boards.

---

This write-up reflects a real bring-up; treat **IP addresses**, **labels**, **MAC addresses**, and **serial device names** as environment-specific examples unless you recreate the identical LAN and hardware batch.
