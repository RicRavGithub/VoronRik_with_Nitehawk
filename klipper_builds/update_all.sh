#!/usr/bin/env bash
set -euo pipefail

KLIPPER_DIR="$HOME/klipper"
BUILD_DIR="$HOME/klipper_builds"
FLASHTOOL="$KLIPPER_DIR/lib/katapult/flashtool.py"
PYTHON_BIN="$HOME/klippy-env/bin/python3"

NITEHAWK_DEV="/dev/serial/by-id/usb-Klipper_rp2040_343434333912A748-if00"
OCTOPUS_DEV="/dev/serial/by-id/usb-Klipper_stm32h723xx_41000D001551303531313638-if00"

SERVICE_STOPPED=0

cleanup() {
  if [ "$SERVICE_STOPPED" -eq 1 ]; then
    sudo systemctl restart klipper-mcu 2>/dev/null || true
    sudo service klipper start || true
  fi
}
trap cleanup EXIT

cd "$KLIPPER_DIR"

if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "Errore: modifiche locali rilevate in $KLIPPER_DIR. Aggiornamento annullato."
  exit 1
fi

git fetch --all -p
git pull --ff-only

sudo service klipper stop
SERVICE_STOPPED=1

# 1. Nitehawk (RP2040 via Katapult flashtool)
make KCONFIG_CONFIG="$BUILD_DIR/config.nitehawk" OUT="$BUILD_DIR/out.nitehawk/" -j4
"$PYTHON_BIN" "$FLASHTOOL" \
   -f "$BUILD_DIR/out.nitehawk/klipper.bin" \
   -d "$NITEHAWK_DEV"

# 2. Octopus motherboard (STM32H723)
make KCONFIG_CONFIG="$BUILD_DIR/config.octopus" OUT="$BUILD_DIR/out.octopus/" flash FLASH_DEVICE="$OCTOPUS_DEV"

# 3. Raspberry Pi Linux MCU (Linux process)
make KCONFIG_CONFIG="$BUILD_DIR/config.rpi" OUT="$BUILD_DIR/out.rpi/" -j4
make KCONFIG_CONFIG="$BUILD_DIR/config.rpi" OUT="$BUILD_DIR/out.rpi/" flash

sudo systemctl restart klipper-mcu 2>/dev/null || true
sudo service klipper start
SERVICE_STOPPED=0

echo "Aggiornamento Klipper, Nitehawk, Octopus e MCU RPI completato."
