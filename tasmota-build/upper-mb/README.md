# Upper-MB build: run from the second 1 MB of the flash

A special image for **one** XY-WFUSB board (second batch, ESP8285H16, 2 MB flash,
MAC `E8:DB:84:71:C1:9B`, now `wfusb10`). All other boards use the normal image.

## Why

A flash test on this board (2026-12-26) showed that the first 1 MB is faulty and the
second 1 MB is good:

| Measurement | First 1 MB | Second 1 MB |
|---|---|---|
| Data errors, two random patterns | 8 of 32 block writes had 1-2 wrong bytes | none |
| Time to erase one 4 KB sector | 1886 ms | 48 ms |

The normal firmware hung in its settings save (a sector erase) and restarted by
watchdog in a loop.

## How it works

1. **Bootloader** (`eboot-upper-mb.patch`): the Arduino core bootloader `eboot`, changed
   to always load the application from flash address `0x101000` and to ignore copy
   commands. It is 4 KB at address `0x0`, the only part left in the first 1 MB.
2. **Flash mapping** (`xy_wfusb_upper_mb.cpp`): the linker flag
   `-Wl,--wrap=Cache_Read_Enable` sends the SDK's mapping call to our function, which
   asks the ROM to map the second 1 MB at `0x40200000`. The addresses in the image do
   not change, so the application needs no other linker script.
3. **Settings** (`xy-wfusb-upper-mb-settings.patch`): the Tasmota settings, EEPROM and
   quick-power-cycle sectors move from `0xF3`-`0xFB` to `0x1E3`-`0x1EB`. Erase commands
   that mean "from program end" only erase the settings and SDK parameter sectors.
4. **No OTA** (`XY_WFUSB_UPPER_MB` block in `../user_config_override.h`): empty OTA URL
   and no upgrade at boot. An OTA would write the first 1 MB; the bootloader ignores the
   result. Image tag: `xywfusb-190-mb2`.

## Build and flash

```bash
cd tasmota-build && ./indockerbuild-upper-mb.sh
```

Board in download mode (IO0 on GND at power-on), then:

```bash
cd flash && .venv/bin/python flash_upper_mb.py /dev/serial-ws10
```

The flash tool erases the second 1 MB, writes both parts with an MD5 check and reads the
bootloader sector back 20 times.

## Limits

- The bootloader still sits in the faulty area and is read at every power-on. If that
  sector stops reading correctly, the board does not start and needs a UART reflash.
- Updates only over UART. Never point this board at the OTA gate.
- "Program size" in the web UI and `Status 4` is wrong on this board.
- Do not connect anything critical to it.

## Verified (2026-12-26)

First boot from an erased second MB, defaults loaded, settings saved to `0x1EA`; Wi-Fi,
name and relay OK; 24 settings saves in a row without a hang; 8 of 8 power cycles booted.
