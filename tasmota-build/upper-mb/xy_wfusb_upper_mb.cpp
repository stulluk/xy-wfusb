/*
  xy_wfusb_upper_mb.cpp - run the application from the second 1 MB of a 2 MB flash.

  For the one XY-WFUSB board whose first 1 MB of flash is faulty. The ROM function
  Cache_Read_Enable(odd_even, mb_count, cache_size) selects which 1 MB of flash is
  mapped at 0x40200000. The SDK asks for the first MB (0, 0, 1); the linker flag
  -Wl,--wrap=Cache_Read_Enable sends every such call here and we ask for the
  second MB (1, 0, 1) instead. The bootloader (eboot-upper-mb.patch) loads the
  RAM segments from the same place, so the image needs no relinking.

  Must stay in RAM: it runs while the flash cache is off.
*/
#if defined(ESP8266) && defined(XY_WFUSB_UPPER_MB)

#include <Arduino.h>

extern "C" void ICACHE_RAM_ATTR __wrap_Cache_Read_Enable(uint8_t odd_even, uint8_t mb_count,
                                                        uint8_t cache_size) {
  (void)odd_even;
  (void)mb_count;
  ((void (*)(uint8_t, uint8_t, uint8_t))0x40004678)(1, 0, cache_size);  // ROM Cache_Read_Enable
}

#endif  // ESP8266 && XY_WFUSB_UPPER_MB
