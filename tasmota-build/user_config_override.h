/*
  user_config_override.h — Sinilink XY-WFUSB custom Tasmota v1.0

  Baked-in behaviour:
  - Module: Generic (USER_TEMPLATE, BASE 18)
  - GPIO: Button1@4, Relay1@5, Led1@14 (green ON with relay ON), LedLink@16
  - Button hold 10 s (KEY_HOLD_TIME 100) → Wi-Fi Manager via Rule1
  - Boot → WifiConfig 4 (retry) after provisioning
  - FriendlyName default: XY-WFUSB (rename per unit after join if needed)

  Reference: https://templates.blakadder.com/sinilink_XY-WFUSB.html
*/

#ifndef _USER_CONFIG_OVERRIDE_H_
#define _USER_CONFIG_OVERRIDE_H_

#undef CFG_HOLDER
#define CFG_HOLDER 8285

#undef PROJECT
#define PROJECT "xy-wfusb"

#undef FRIENDLY_NAME
#define FRIENDLY_NAME "XY-WFUSB"

#undef MODULE
#define MODULE USER_MODULE

#undef FALLBACK_MODULE
#define FALLBACK_MODULE USER_MODULE

#define USER_TEMPLATE \
  "{\"NAME\":\"XY-WFUSB\",\"GPIO\":[1,1,0,1,32,224,0,0,0,0,288,0,544,0],\"FLAG\":0,\"BASE\":18}"

#undef KEY_HOLD_TIME
#define KEY_HOLD_TIME 100

#undef MQTT_BUTTONS
#define MQTT_BUTTONS true

#define USER_RULE1 \
  "on button1#state=3 do wificonfig 2 endon on system#boot do wificonfig 4 endon"

#define USER_BACKLOG "Rule1 1"

#endif
