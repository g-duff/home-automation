#!/usr/bin/env bash
# Build and flash the OpenThread RCP firmware (ESP-IDF example ot_rcp) onto the
# ESP32-H2-Zero. ESP-IDF runs in a Podman container, so nothing is installed on
# the host.
#
# Usage:
#   ./flash.sh shell   open a shell in the container (menuconfig, exploring)
#   ./flash.sh build   build the firmware
#   ./flash.sh flash   build, then flash the board
#
# Override the defaults below with environment variables if needed:
#   IDF_IMAGE=docker.io/espressif/idf:v5.5.6 BOARD_BY_ID=/dev/serial/by-id/... ./flash.sh flash

set -euo pipefail

# Pinned on purpose. Change it deliberately, and note the new version in README.md.
IDF_IMAGE="${IDF_IMAGE:-docker.io/espressif/idf:v5.5.6}"

# Stable name for this board (see README.md). The kernel's ttyACM number can change.
BOARD_BY_ID="${BOARD_BY_ID:-/dev/serial/by-id/usb-Espressif_USB_JTAG_serial_debug_unit_80:F1:B2:02:BE:89-if00}"

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mkdir -p "$HERE/work"

# Podman needs the real device node, not the by-id symlink.
DEVICE="$(readlink -f "$BOARD_BY_ID" || true)"
if [ ! -c "${DEVICE:-}" ]; then
  echo "Board not found at: $BOARD_BY_ID" >&2
  echo "Check the cable, then run: ls -l /dev/serial/by-id/" >&2
  exit 1
fi

in_container() {
  podman run --rm -it \
    -v "$HERE:/radio:Z" \
    --device "$DEVICE" \
    --group-add keep-groups \
    -e DEVICE="$DEVICE" \
    -w /radio/work \
    "$IDF_IMAGE" \
    "$@"
}

# Runs inside the container. Copies the example once, applies our defaults on top
# of the example's own, sets the target once, and refuses to go on if the RCP
# transport is not USB Serial/JTAG (the example defaults to UART).
PREPARE='
set -euo pipefail
[ -d ot_rcp ] || cp -r "$IDF_PATH/examples/openthread/ot_rcp" ot_rcp
cd ot_rcp
grep -q "^CONFIG_IDF_TARGET=\"esp32h2\"" sdkconfig 2>/dev/null || \
  idf.py -DSDKCONFIG_DEFAULTS="sdkconfig.defaults;/radio/sdkconfig.defaults" set-target esp32h2
if ! grep -q "^CONFIG_OPENTHREAD_RCP_USB_SERIAL_JTAG=y" sdkconfig; then
  echo "The RCP transport is not USB Serial/JTAG. See Troubleshooting in README.md." >&2
  exit 1
fi
'

case "${1:-}" in
  shell)
    in_container bash -c '
      [ -d ot_rcp ] || cp -r "$IDF_PATH/examples/openthread/ot_rcp" ot_rcp
      cd ot_rcp
      exec bash'
    ;;
  build)
    in_container bash -c "${PREPARE}idf.py build"
    ;;
  flash)
    in_container bash -c "${PREPARE}idf.py -p \"\$DEVICE\" build flash"
    ;;
  *)
    echo "Usage: $0 {shell|build|flash}" >&2
    exit 2
    ;;
esac
