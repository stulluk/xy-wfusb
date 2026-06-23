/*
  user_config_override.h — Sinilink XY-WFUSB custom Tasmota v1.4

  Baked-in behaviour:
  - Module: Generic (USER_TEMPLATE, BASE 18)
  - GPIO: Button1@4, Relay1@5, Led1@14 (green ON with relay ON), LedLink@16
  - SetOption73 ON: decouple physical button from relay (Rule1 handles toggle)
  - Button hold 10 s (KEY_HOLD_TIME 100) → Wi-Fi Manager via Rule1
  - Boot → WifiConfig 4 (retry) after provisioning
  - FriendlyName default: XY-WFUSB (rename per unit after join if needed)

  v1.1 fix: USER_TEMPLATE alone does NOT activate runtime GPIO (JsonTemplate only
  stores the template blob). USER_BACKLOG applies Module 18 + pin roles explicitly.
  v1.4 fix: Module 18 before GPIO in USER_BACKLOG (module change clears pin roles).

  Reference: https://templates.blakadder.com/sinilink_XY-WFUSB.html
 */

#ifndef _USER_CONFIG_OVERRIDE_H_
#define _USER_CONFIG_OVERRIDE_H_

#undef CFG_HOLDER
#define CFG_HOLDER 8289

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
  "on button1#state=10 do power1 toggle endon on button1#state=3 do wificonfig 2 endon on system#boot do wificonfig 4 endon"

#define USER_BACKLOG \
  "Module 18; GPIO4 32; GPIO5 224; GPIO14 288; GPIO16 544; SetOption73 1; Rule1 1"

#endif
