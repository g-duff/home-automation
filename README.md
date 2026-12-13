# home-automation

Matter-over-Thread smart home, running as three pods in k3s.

No vendor hub. No cloud. Nothing installed on the Pi except k3s.
The whole stack is `kubectl apply -k base/`.

```
   You (phone / browser)
        |
        |  http://ha.home.arpa   (Traefik, plain HTTP, LAN only)
        v
+-- Host - k3s ----------- namespace: home-automation ------------------------+
|                                                                             |
|  +------------------+   ws://localhost:5580   +------------------------+    |
|  |  Home Assistant  | ----------------------> |      Matter server     |    |
|  |  :8123  /config  |                         |  :5580 (localhost)     |    |
|  +--------+---------+                         |  /data                 |    |
|           |                                   +-----------+------------+    |
|           | REST 127.0.0.1:8081                           |                 |
|           | (Thread network -> phone)                     | IPv6, routed    |
|           v                                               v                 |
|  +---------------------------------------------------------------------+    |
|  |  OTBR - OpenThread Border Router            /data (Thread network)  |    |
|  +-----------------------------------+---------------------------------+    |
|                                      |                                      |
+--------------------------------------|--------------------------------------+
                                       | USB
                               +-------+-------+
                               |   ESP32-H2    |   RCP firmware (ot_rcp)
                               +-------+-------+
                                       . 802.15.4 / Thread mesh
               +-----------------------+-----------------------+
               |                       |                       |
         [ Device 1 ]            [ Device 2 ]             [ more... ]
```

All three pods share the Pi's network, so `localhost` means the Pi.
Only Home Assistant is routed to the LAN. The Matter server has no auth and stays on localhost.

## Why k3s

- Mature tooling. kubectl and k9s give logs, shells, rollouts and a live view of every pod.
- Config lives in git. Pinned images, reviewable changes, one command to apply.
- Roll forward or back by changing one line.

## Layout

```
base/             namespace, OTBR, Matter server, Home Assistant, route
pairing/          overlay: Matter server as root with Bluetooth, for pairing only
radio/            flash the ESP32-H2 Thread radio from a container (Podman)
network-setup.sh  form / show / restore the Thread network
```

## Bring-up

1. Flash the radio: `radio/flash.sh flash`
2. Deploy: `kubectl apply -k base/`
3. Form the Thread network: `./network-setup.sh`
4. Add devices from the Home Assistant app (Matter, with the OTBR integration set as the preferred Thread network).
5. Fallback if the phone route fails: `kubectl apply -k pairing/`, pair in the Matter dashboard over an SSH tunnel, then `kubectl apply -k base/`.

Matter dashboard: `ssh -L 5580:127.0.0.1:5580 <pi>` then <http://localhost:5580>.

## Rules

- The Thread dataset is a secret. Never commit it or paste it anywhere.
- Pin every image. OTBR goes by digest, the others by tag.
- Config is in git, state is not. The Thread network, the pairings and Home Assistant's `/config` live in volumes. Back them up.
- Pairing mode runs as root. Leave it on only while pairing.
