# Thread radio firmware

Firmware for the ESP32-H2-Zero, which acts as the Thread radio (an OpenThread
RCP, Radio Co-Processor) for the OTBR pod. It is built from Espressif's `ot_rcp`
example, so only the recipe lives here, not the example's code.

| File | What it is |
| --- | --- |
| `flash.sh` | Builds and flashes the firmware using ESP-IDF in a Podman container |
| `sdkconfig.defaults` | Our settings on top of the example's defaults (USB transport) |
| `work/` | Scratch copy of the example and build output. Gitignored |

## Versions and identifiers

Keep these current if you change them.

- ESP-IDF image: `docker.io/espressif/idf:v5.5.6` (pinned in `flash.sh`)
- Target: `esp32h2`, transport: USB Serial/JTAG
- Board path: `/dev/serial/by-id/usb-Espressif_USB_JTAG_serial_debug_unit_80:F1:B2:02:BE:89-if00`
  - The OTBR pod uses this path, not `/dev/ttyACM0`, because the ttyACM number
    can change. The ID contains the board's serial number, so a replacement
    board has a different path and the OTBR manifest needs updating.

## Prerequisites

- Linux machine with Podman, running as a user in the `dialout` group
- A USB data cable (a charge-only cable won't work)
- The board plugged in, with the path above listed by `ls -l /dev/serial/by-id/`

## Build and flash

```
chmod +x flash.sh      # first time only
./flash.sh build       # build only
./flash.sh flash       # build, then flash
```

The first run pulls the image and builds everything, so it takes a few minutes.
`flash.sh` stops if the RCP transport is not USB Serial/JTAG, before anything is
flashed.

After flashing, check the board is still listed:

```
ls -l /dev/serial/by-id/
```

Then continue with the border router (step 2 on the whiteboard).

## First-time setup (record what you did)

This was the exploratory pass. Note anything that differs from the above.

1. `./flash.sh shell` opens a shell in `work/ot_rcp` inside the container.
2. `idf.py menuconfig`. Check Component config > OpenThread > Thread Core Features >
   Thread Radio Co-Processor Feature > "The RCP transport type" is "USB RCP".
3. If you changed anything, run `idf.py save-defconfig` and copy the result:
   `cp sdkconfig.defaults /radio/sdkconfig.defaults`
4. Exit, then run `./flash.sh flash`.

## Troubleshooting

- **"Board not found"**: wrong cable, or the board isn't plugged in. Run
  `ls -l /dev/serial/by-id/`.
- **"The RCP transport is not USB Serial/JTAG"**: the USB option depends on the
  secondary console being USB Serial/JTAG. Open `./flash.sh shell`, run
  `idf.py menuconfig`, and set the secondary console channel to USB Serial/JTAG
  (Component config > ESP System Settings), then pick "USB RCP" as above.
- **Flash can't connect**: hold BOOT while replugging the board, then retry.
- **An error at the very end about the port disappearing**: usually just the
  board resetting. Check the flash step itself reported success.
- **Permission denied on the device**: add yourself to `dialout`
  (`sudo usermod -aG dialout $USER`), then log out and back in.
- **Start clean after changing the image version**: delete `work/` and rerun.

## Not committed

The Thread network dataset and any pairing codes. Keep them out of this repo.
