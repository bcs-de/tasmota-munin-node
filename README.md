# tasmota-munin-node

Native Munin Node (`TCP port 4949`) implemented in Berry Script for **ESP32-based Tasmota** devices (e.g. NOUS A1T / A8T with ESP32).

## Monitored Graphs

* **`uptime`** – Device uptime in days (uses 64-bit `UptimeSec` to avoid the 24.85-day signed 32-bit `millis()` overflow)
* **`memory`** – Free ESP32 heap memory (Bytes)
* **`wifi`** – Wi-Fi signal strength (`RSSI` in dBm)
* **`relay`** – Relay state (`0 = OFF`, `1 = ON`)
* **`power`** – Active power (`W`) and apparent power (`VA`) *(auto-detected)*
* **`energy`** – Average power consumption (`DERIVE` from `energy.total`) *(auto-detected)*
* **`voltage`** – Mains voltage (`V`) *(auto-detected)*
* **`current`** – Mains current (`A`) *(auto-detected)*

## Installation

1. Upload `autoexec.be` via the Tasmota Web UI (**Consoles → Manage File system**).
2. Restart Tasmota (`Restart 1`) or run `load("autoexec.be")` in the Berry console.
3. Add the device to your Munin master (`/etc/munin/munin-conf.d/tasmota.conf`):

```
    [nous4.fritz.box]
        address nous4.fritz.box
        use_node_name yes
```

## License

GNU General Public License v2 (GPLv2)
