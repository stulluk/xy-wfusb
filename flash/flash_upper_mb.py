#!/usr/bin/env python3
"""Flash the XY-WFUSB upper-MB image (bootloader at 0x0, application at 0x101000).

For the one board whose first 1 MB of flash is faulty. Everything happens in one
bootloader session, because RST is not wired and a second esptool run would need
another power cycle. The board must be in download mode (IO0 on GND at power-on).

Usage: flash_upper_mb.py [serial_port] [boot.bin] [app.bin]
"""
from __future__ import annotations

import hashlib
import pathlib
import sys
import time

from esptool.targets import ESP8266ROM

HERE = pathlib.Path(__file__).resolve().parent
NAME = "xy-wfusb-custom-tasmota-v1.9-upper-mb"
APP_ADDR = 0x101000
UPPER_MB = 0x100000
SECTOR = 0x1000
FLASH_2MB_40M = 0x30  # image header byte 3: 2 MB, 40 MHz


def say(*args: object) -> None:
  """Print one timestamped progress line at once."""
  print(time.strftime("%T"), *args, flush=True)


def write_verified(esp: ESP8266ROM, addr: int, data: bytes, tries: int = 5) -> None:
  """Write data at addr and check the flash MD5; retry, exit when it never matches."""
  want = hashlib.md5(data).hexdigest()
  block = esp.FLASH_WRITE_SIZE
  for attempt in range(1, tries + 1):
    esp.flash_begin(len(data), addr)
    for pos in range(0, len(data), block):
      esp.flash_block(data[pos:pos + block].ljust(block, b"\xff"), pos // block, timeout=10)
    esp.read_reg(ESP8266ROM.CHIP_DETECT_MAGIC_REG_ADDR, timeout=10)  # wait for the last write
    if esp.flash_md5sum(addr, len(data)) == want:
      say(f"0x{addr:06x}: {len(data)} bytes written and verified (attempt {attempt})")
      return
    say(f"0x{addr:06x}: MD5 mismatch on attempt {attempt}")
  raise SystemExit(f"write at 0x{addr:06x} failed {tries} times")


def main() -> None:
  """Erase the second MB, write both parts and re-read the bootloader sector."""
  port = sys.argv[1] if len(sys.argv) > 1 else "/dev/serial-ws10"
  boot = bytearray(pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else HERE / f"{NAME}-boot.bin").read_bytes())
  app = pathlib.Path(sys.argv[3] if len(sys.argv) > 3 else HERE / f"{NAME}-app.bin").read_bytes()
  if len(boot) != SECTOR or boot[0] != 0xE9 or app[0] != 0xE9:
    raise SystemExit("unexpected image files")
  boot[3] = FLASH_2MB_40M  # the SDK takes the flash size from this header

  rom = ESP8266ROM(port, 115200)
  rom.connect("no_reset", 10)
  say("MAC", ":".join(f"{b:02x}" for b in rom.read_mac()))
  esp = rom.run_stub()
  esp.change_baud(460800)
  esp.flash_set_parameters(2 * UPPER_MB)

  start = time.time()
  esp.erase_region(UPPER_MB, UPPER_MB)
  say(f"second MB erased in {time.time() - start:.0f} s")
  esp.erase_region(SECTOR, SECTOR)  # old image header of a normal build, if any
  write_verified(esp, APP_ADDR, app)
  write_verified(esp, 0, bytes(boot))

  want = hashlib.md5(bytes(boot)).hexdigest()
  good = sum(esp.flash_md5sum(0, SECTOR) == want for _ in range(20))
  say(f"bootloader sector re-read: {good}/20 correct")
  if good != 20:
    raise SystemExit("bootloader sector does not read back reliably")
  say("done. Remove IO0 from GND, then power-cycle the board.")


if __name__ == "__main__":
  main()
