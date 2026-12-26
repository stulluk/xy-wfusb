/*
  user_config_override.h — Sinilink XY-WFUSB custom Tasmota v1.9

  Slim build + Plan B auto-OTA (boot → Upgrade 1). ADS1115/I2C removed.
  OTA gate returns 304 when x-ESP8266-version matches latest.tag;
  firmware treats only HTTP_UPDATE_OK as a real flash (no reboot loop).

  CODE_IMAGE_STR "xywfusb-190" is the deploy tag checked by the OTA gate.
 */

#ifndef _USER_CONFIG_OVERRIDE_H_
#define _USER_CONFIG_OVERRIDE_H_

#undef CFG_HOLDER
#define CFG_HOLDER 8294

#undef PROJECT
#define PROJECT "xy-wfusb"

#undef FRIENDLY_NAME
#define FRIENDLY_NAME "XY-WFUSB"

#undef MODULE
#define MODULE USER_MODULE

#undef FALLBACK_MODULE
#define FALLBACK_MODULE USER_MODULE

#undef CODE_IMAGE_STR
#define CODE_IMAGE_STR "xywfusb-190"

/* Blakadder XY-WFUSB: Button1@4, Relay1@5, Led1@14, LedLink@16 */
#define USER_TEMPLATE \
  "{\"NAME\":\"XY-WFUSB\",\"GPIO\":[1,1,0,1,32,224,0,0,0,0,288,0,544,0],\"FLAG\":0,\"BASE\":18}"

#undef KEY_HOLD_TIME
#define KEY_HOLD_TIME 100

#undef MQTT_USE
#define MQTT_USE false

#undef MQTT_BUTTONS
#define MQTT_BUTTONS false

#undef OTA_URL
#define OTA_URL "http://dc4.kernelmax.com/wfusb-ota/xy-wfusb-custom-tasmota-v1.6-test.bin.gz"

/* Strip unused features (slim). No I2C / ADS1115. */
#undef USE_I2C
#undef USE_ADS1115
#undef USE_ARDUINO_OTA
#undef USE_DOMOTICZ
#undef USE_HOME_ASSISTANT
#undef USE_TASMOTA_DISCOVERY
#undef USE_MQTT_TLS
#undef USE_KNX
#undef USE_DALI
#undef USE_ENHANCED_GUI_WIFI_SCAN
#undef USE_WEBSEND_RESPONSE
#undef USE_EMULATION
#undef USE_EMULATION_HUE
#undef USE_EMULATION_WEMO
#undef USE_CUSTOM
#undef USE_DISCOVERY
#undef USE_SCRIPT
#undef USE_ROTARY_V1
#undef USE_SONOFF_RF
#undef USE_RF_FLASH
#undef USE_SONOFF_SC
#undef USE_ARMTRONIX_DIMMERS
#undef USE_PS_16_DZ
#undef USE_SONOFF_IFAN
#undef USE_BUZZER
#undef USE_ARILUX_RF
#undef USE_SHUTTER
#undef USE_DEEPSLEEP
#undef USE_EXS_DIMMER
#undef USE_HOTPLUG
#undef USE_DEVICE_GROUPS
#undef USE_PWM_DIMMER
#undef USE_PWM_DIMMER_REMOTE
#undef USE_KEELOQ
#undef USE_SONOFF_D1
#undef USE_SHELLY_DIMMER
#undef USE_WS2812
#undef USE_MY92X1
#undef USE_SM16716
#undef USE_SM2135
#undef USE_SM2335
#undef USE_BP5758D
#undef USE_SONOFF_L1
#undef USE_ELECTRIQ_MOODL
#undef USE_LIGHT_PALETTE
#undef USE_LIGHT_VIRTUAL_CT
#undef USE_DGR_LIGHT_SEQUENCE
#undef USE_COUNTER
#undef USE_ADC_VCC
#undef USE_DS18x20
#undef USE_SPI
#undef USE_DISPLAY
#undef USE_MHZ19
#undef USE_SENSEAIR
#undef USE_PMS5003
#undef USE_NOVA_SDS
#undef USE_HPMA
#undef USE_SR04
#undef USE_ME007
#undef USE_DYP
#undef USE_SERIAL_BRIDGE
#undef USE_MODBUS_BRIDGE
#undef USE_TCP_BRIDGE
#undef USE_MP3_PLAYER
#undef USE_AZ7798
#undef USE_PN532_HSU
#undef USE_ZIGBEE
#undef USE_RDM6300
#undef USE_IBEACON
#undef USE_GPS
#undef USE_HM10
#undef USE_HRXL
#undef USE_TASMOTA_CLIENT
#undef USE_OPENTHERM
#undef USE_MIEL_HVAC
#undef USE_PROJECTOR_CTRL
#undef USE_AS608
#undef USE_TFMINIPLUS
#undef USE_HRG15
#undef USE_VINDRIKTNING
#undef USE_LOX_O2
#undef USE_ENERGY_SENSOR
#undef USE_ENERGY_MARGIN_DETECTION
#undef USE_ENERGY_DUMMY
#undef USE_HLW8012
#undef USE_CSE7766
#undef USE_PZEM004T
#undef USE_PZEM_AC
#undef USE_PZEM_DC
#undef USE_MCP39F501
#undef USE_SDM72
#undef USE_SDM120
#undef USE_SDM230
#undef USE_SDM630
#undef USE_DDS2382
#undef USE_DDSU666
#undef USE_SOLAX_X1
#undef USE_LE01MR
#undef USE_BL09XX
#undef USE_TELEINFO
#undef USE_IEM3000
#undef USE_BL6523
#undef USE_WE517
#undef USE_MODBUS_ENERGY
#undef USE_IR_REMOTE
#undef USE_IR_RECEIVE

/* Plan B: ~20 s after boot, check OtaUrl (304 if already current) */
#define USER_RULE1 \
  "on button1#state=10 do power1 toggle endon on button1#state=3 do wificonfig 2 endon on system#boot do backlog wificonfig 4; delay 200; upgrade 1 endon"

#define USER_BACKLOG \
  "Module 18; GPIO4 32; GPIO5 224; GPIO14 288; GPIO16 544; SetOption73 1; SetOption65 1; Rule1 1"

/* Special build for the one board whose first 1 MB of flash is faulty (see
   upper-mb/README.md, built by indockerbuild-upper-mb.sh). It runs from the second
   1 MB and must never update itself: no OTA URL, no boot-time upgrade. */
#ifdef XY_WFUSB_UPPER_MB
#undef CODE_IMAGE_STR
#define CODE_IMAGE_STR "xywfusb-190-mb2"
#undef OTA_URL
#define OTA_URL ""
#undef USER_RULE1
#define USER_RULE1 \
  "on button1#state=10 do power1 toggle endon on button1#state=3 do wificonfig 2 endon on system#boot do wificonfig 4 endon"
#endif

#endif
