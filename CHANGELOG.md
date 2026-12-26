# Changelog — Sinilink XY-WFUSB custom Tasmota

All notable changes to the custom firmware (`tasmota-build/user_config_override.h`)
and related flash tooling are documented here.

Base Tasmota: **v15.4.0**. Binary names: `flash/xy-wfusb-custom-tasmota-vX.Y.bin`.
`CfgHolder` must bump when baked defaults change so `Reset 4` reloads them.

---

## [v1.9] — 2026-12-26

**CfgHolder:** `8294` (unchanged, so OTA keeps all settings) · **tag:** `xywfusb-190`

### Fixed
- The blue link LED (GPIO16) now follows Wi-Fi: lit while connected, blinking while
  not. Before, it was off after connecting and turned on only as a side effect of the
  boot OTA check (about 26 s after power-on), because Tasmota forces the link LED on
  during an OTA check and does not reset it when the check ends without a restart.
  Patch: `patches/xy-wfusb-link-led-follows-wifi.patch`.

### Build
- PlatformIO pinned to 6.1.x (`>=6.1,<6.2`): 6.2.0 broke the build with a missing
  SCons module.

### Verified
- WFUSB6 (2 MB), erased flash over UART: defaults, Wi-Fi (joined on slot 2), relay, power
  cycle and the 304 OTA check OK. An OTA update to a build with the same LED fix
  also passed, and the blue LED was confirmed by eye on that build.
- WFUSB4 (1 MB): OTA from v1.8 kept all settings; relay, restart and 304 check OK.

### Added
- Upper-MB build for the one board with a faulty first 1 MB of flash (`wfusb10`):
  runs from the second 1 MB, no OTA, tag `xywfusb-190-mb2`. See
  `tasmota-build/upper-mb/README.md`, `indockerbuild-upper-mb.sh`, `flash/flash_upper_mb.py`.
- `flash_xy_wfusb.sh`: `ERASE_BEFORE=1` now erases inside the write run, so no second
  power cycle is needed.

### Not deployed yet
- Set `latest.tag` on the OTA gate to `xywfusb-190` together with the new binary.
  While the gate still says `xywfusb-180`, a v1.9 board downgrades itself to v1.8
  about 20 s after boot.

---

## [v1.8] — 2026-09-28

**CfgHolder:** `8294` · **tag:** `xywfusb-180`

### Changed
- Version/tag bump only (same slim defaults as v1.7; no ADS).

### Verified
- WFUSB2/3 stock→v1.7 (2-step), then all three Restart→v1.8 auto-OTA.

---

## [v1.7] — 2026-09-28

**CfgHolder:** `8293` · **tag:** `xywfusb-170`

### Removed
- **ADS1115 / I2C** (GPIO1 SCL, GPIO3 SDA, Sensor12, I2CDriver13).
  Header RX/TX left as User again (UART available when needed).

### Kept
- Slim feature set, Plan B boot auto-OTA, WiFi preserve on CFG_HOLDER bump.

### Verified
- WFUSB4: Restart-only upgrade from `xywfusb-161` → `xywfusb-170`; WiFi kept.

---

## [v1.6.1-test] — 2026-09-28

**CfgHolder:** `8292` · **tag:** `xywfusb-161`

### Added (Plan B)
- Boot Rule: after WiFi settle, `Upgrade 1` against OtaUrl.
- OTA gate on dc4 (`wfusb-ota-gate`): returns **304** when client
  `x-ESP8266-version` already contains `latest.tag`.
- Firmware patch: treat 304 as “already current” (no restart loop).

### Notes
- Same download URL as v1.6-test (filename unchanged); version is in image tag.
- Verified: WFUSB4 Restart → auto OTA to `15.4.0(xywfusb-161)`; WiFi kept.

---

## [v1.6-test] — 2026-09-28

**CfgHolder:** `8291`

### Added
- Slim build: strip unused RF/IR/energy/display/etc.; keep relay/button/LEDs/Rules/web/OTA.
- **ADS1115** (`USE_ADS1115`) on header **TX=GPIO1/SCL**, **RX=GPIO3/SDA**, addr **0x48**.
- `Sensor12 D0` (differential A0−A1 / A2−A3) via USER_BACKLOG + boot Rule1.
- Default **OtaUrl** → `http://dc4.kernelmax.com/wfusb-ota/xy-wfusb-custom-tasmota-v1.6-test.bin.gz`
- **MQTT off** by default (`MQTT_USE false` / SetOption3).
- Patch: **preserve WiFi SSID/password** when `CFG_HOLDER` changes (defaults reload, WiFi stays).

### Size
- Program ~**515 KB**, Free ~**488 KB** on ESP8285 1 MB (was ~655 / 348 on v1.5).
- OTA from fat v1.5 needs **two-step** (minimal then full); later slim→slim is one-step.

### Notes
- Wiring diagram: `docs/xy-wfusb-ads1115-wiring.svg`
- Auto-OTA (plan B) **not** in this build — function verification first.
- Without ADS hardware wired, `I2CScan` / `Sensor12` show no device (expected).

---

## [v1.5] — 2026-09-27

**CfgHolder:** `8290`

### Added
- **`SetOption65 1`** in `USER_BACKLOG` — disable WiFi modem sleep by default.
  USB-powered modules do not need modem sleep; HTTP/API latency improves
  (lab measurement on WFUSB1: Status0 warm ~650 ms → ~260 ms after live
  `SetOption65 1` on v1.4).

### Notes
- Fresh UART flash or `Reset 4` applies the new default.
- Units already on v1.4 keep runtime NVS until flash / reset; apply live
  `SetOption65 1` or flash v1.5 if you want the same behaviour without waiting.

---

## [v1.4] — 2026-06-23

**CfgHolder:** `8289`

### Fixed
- **`USER_BACKLOG` order:** `Module 18` **before** GPIO pin roles.
  Earlier builds set GPIOs then `Module 18`, which cleared pins to `None`
  after `Reset 4` even though Rule1 / SetOption73 survived.

### Verified
- Fresh UART flash + Wi‑Fi join: GPIO, Rule1, SetOption73/32, Power1 OK
  without `apply_xy_wfusb_tasmota_api.sh` (unit #4).
- OTA two-step on ESP8285 1 MB (minimal then full) for unit #1.

---

## [v1.3] — 2026-06-23

**CfgHolder:** `8288`

### Added
- **`SetOption73 1`** in `USER_BACKLOG` so the physical button is decoupled
  from the relay on first boot / reset (Rule1 owns short-press toggle).

### Notes
- Still had GPIO-before-Module backlog order (fixed in v1.4).

---

## [v1.2] — 2026-06-23

**CfgHolder:** `8287`

### Changed
- **Rule1** short press: `button1#state=10` → `Power1 toggle`
  (required when SetOption73 is ON; direct button→relay is disabled).

### Unchanged in rules
- Hold 10 s (`state=3`) → `WifiConfig 2` (AP portal).
- Boot → `WifiConfig 4` (retry).

---

## [v1.1] — 2026-06-23

**CfgHolder:** `8286`

### Added
- **`USER_BACKLOG`** to apply Module 18 + GPIO roles at runtime.
  `USER_TEMPLATE` alone stores the template JSON but does not activate pins.

### Notes
- Backlog GPIO order was wrong for module switch / `Reset 4` (see v1.4).

---

## [v1.0] — 2026-06-23

**CfgHolder:** `8285`

### Added
- Initial custom build for Sinilink XY-WFUSB (ESP8285).
- **`USER_TEMPLATE`** (Blakadder-compatible; Led1 on GPIO14).
- **`USER_RULE1`:** hold → Wi‑Fi Manager; boot → WifiConfig 4.
- **`KEY_HOLD_TIME` 100** (10 s hold).
- FriendlyName default `XY-WFUSB`.

### Limitations
- Runtime GPIO often still needed **`apply_xy_wfusb_tasmota_api.sh`** after join.
- SetOption73 / short-press Rule path incomplete vs later versions.
