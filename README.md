# htutils

Bluetooth utilities for macOS.

## bt-shell

Interactive RFCOMM shell client. Opens a bidirectional serial connection to a paired Bluetooth device.

### Usage

```
swift bt-shell.swift <address> [channel]
```

- `address` — Bluetooth device address in `XX:XX:XX:XX:XX:XX` format
- `channel` — RFCOMM channel number (default: 1)

### Examples

```bash
swift bt-shell.swift A4:B1:C1:D7:EC:9E
swift bt-shell.swift A4:B1:C1:D7:EC:9E 2
```

### Controls

- **Ctrl+]** — Disconnect and exit

### Requirements

- macOS (uses IOBluetooth framework)
- Swift 5+
