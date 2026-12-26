#!/usr/bin/env python3
"""Wait for ESP8266 UART download boot banner, then erase+flash with no_reset."""
from __future__ import annotations

import os
import subprocess
import sys
import time

import serial

PORT = os.environ.get("PORT", "/dev/serial-ws6")
BIN = os.environ.get(
    "BIN",
    os.path.join(os.path.dirname(__file__), "xy-wfusb-custom-tasmota-v1.5.bin"),
)
VENV_PY = os.path.join(os.path.dirname(__file__), ".venv", "bin", "python")
TIMEOUT_S = int(os.environ.get("TIMEOUT_S", "300"))


def log(msg: str) -> None:
    print(msg, flush=True)


def main() -> int:
    if not os.path.isfile(BIN):
        log(f"Missing firmware: {BIN}")
        return 1
    if not os.path.isfile(VENV_PY):
        log(f"Missing venv python: {VENV_PY}")
        return 1

    log(f"[autoflash] waiting on {PORT} for boot mode:(1,*) up to {TIMEOUT_S}s")
    deadline = time.time() + TIMEOUT_S

    while time.time() < deadline:
        try:
            s = serial.Serial()
            s.port = PORT
            s.baudrate = 74880
            s.timeout = 0.2
            s.dsrdtr = False
            s.rtscts = False
            s.dtr = False
            s.rts = False
            s.open()
            s.setDTR(False)
            s.setRTS(False)
            buf = b""
            t_end = time.time() + 2.0
            while time.time() < t_end:
                chunk = s.read(256)
                if not chunk:
                    continue
                buf += chunk
                text = buf.decode("latin1", "replace")
                if "boot mode:(1," in text:
                    log(f"[autoflash] download boot seen:\n{text[-240:]}")
                    s.close()
                    time.sleep(0.35)
                    erase = [
                        VENV_PY,
                        "-m",
                        "esptool",
                        "--chip",
                        "esp8266",
                        "--port",
                        PORT,
                        "--before",
                        "no_reset",
                        "--after",
                        "no_reset",
                        "erase_flash",
                    ]
                    write = [
                        VENV_PY,
                        "-m",
                        "esptool",
                        "--chip",
                        "esp8266",
                        "--port",
                        PORT,
                        "--before",
                        "no_reset",
                        "--after",
                        "hard_reset",
                        "write_flash",
                        "--flash_mode",
                        "dout",
                        "--flash_freq",
                        "40m",
                        "--flash_size",
                        "detect",
                        "0x0",
                        BIN,
                    ]
                    log("[autoflash] erase_flash...")
                    r1 = subprocess.run(erase, capture_output=True, text=True, check=False)
                    sys.stdout.write(r1.stdout)
                    sys.stdout.write(r1.stderr)
                    sys.stdout.flush()
                    if r1.returncode != 0:
                        log(f"[autoflash] ERASE FAIL rc={r1.returncode}")
                        return 2
                    log("[autoflash] write_flash...")
                    r2 = subprocess.run(write, capture_output=True, text=True, check=False)
                    sys.stdout.write(r2.stdout)
                    sys.stdout.write(r2.stderr)
                    sys.stdout.flush()
                    if r2.returncode != 0:
                        log(f"[autoflash] WRITE FAIL rc={r2.returncode}")
                        return 3
                    log("[autoflash] SUCCESS")
                    return 0
                if "boot mode:(3," in text:
                    log("[autoflash] flash boot (3,*) — IO0 may not be held to GND")
            s.close()
        except Exception as exc:  # noqa: BLE001 — keep waiting on transient port errors
            log(f"[autoflash] err: {exc}")
            time.sleep(1.0)
        time.sleep(0.15)

    log("[autoflash] TIMEOUT — no download boot seen")
    return 1


if __name__ == "__main__":
    sys.exit(main())
