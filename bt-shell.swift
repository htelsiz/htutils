#!/usr/bin/env swift
// bt-shell — Bluetooth RFCOMM shell client for macOS
// Opens an interactive serial connection to a paired Bluetooth device.
// The remote device must be running an RFCOMM listener (e.g. rfcomm watch + getty).
//
// Usage: bt-shell <bluetooth-address> [channel]
//   address:  XX:XX:XX:XX:XX:XX format
//   channel:  RFCOMM channel number (default: 1)
//
// Example:
//   bt-shell A4:B1:C1:D7:EC:9E
//   bt-shell A4:B1:C1:D7:EC:9E 2
//
// Press Ctrl+] to disconnect.

import Foundation
import IOBluetooth

class RFCOMMClient: NSObject, IOBluetoothRFCOMMChannelDelegate {
    var channel: IOBluetoothRFCOMMChannel?
    var oldTermios = termios()

    func connect(address: String, channelID: UInt8) {
        guard let device = IOBluetoothDevice(addressString: address) else {
            fputs("Error: could not find device \(address)\n", stderr)
            exit(1)
        }

        fputs("Connecting to \(address) on channel \(channelID)...\n", stderr)

        var rfcommChannel: IOBluetoothRFCOMMChannel?
        let result = device.openRFCOMMChannelSync(
            &rfcommChannel, withChannelID: channelID, delegate: self)

        if result != kIOReturnSuccess {
            fputs("Failed to open RFCOMM channel (error \(result))\n", stderr)
            exit(1)
        }

        self.channel = rfcommChannel
        fputs("Connected. Press Ctrl+] to disconnect.\n", stderr)

        enableRawMode()
        installSignalHandlers()

        DispatchQueue.global().async { [weak self] in
            let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: 1024)
            defer { buf.deallocate() }
            while true {
                let n = read(STDIN_FILENO, buf, 1024)
                if n <= 0 { break }
                if n == 1 && buf[0] == 0x1d {  // Ctrl+]
                    self?.disconnect()
                    break
                }
                let mutable = UnsafeMutableRawPointer(buf)
                rfcommChannel?.writeSync(mutable, length: UInt16(n))
            }
        }

        RunLoop.current.run()
    }

    func enableRawMode() {
        tcgetattr(STDIN_FILENO, &oldTermios)
        var raw = oldTermios
        cfmakeraw(&raw)
        tcsetattr(STDIN_FILENO, TCSANOW, &raw)
    }

    func restoreTerminal() {
        tcsetattr(STDIN_FILENO, TCSANOW, &oldTermios)
    }

    func installSignalHandlers() {
        let handler: @convention(c) (Int32) -> Void = { _ in
            // Best-effort terminal restore on unexpected termination
            var original = termios()
            tcgetattr(STDIN_FILENO, &original)
            original.c_lflag |= UInt(ECHO | ICANON)
            tcsetattr(STDIN_FILENO, TCSANOW, &original)
            exit(1)
        }
        signal(SIGINT, handler)
        signal(SIGTERM, handler)
    }

    func disconnect() {
        restoreTerminal()
        channel?.close()
        fputs("\nDisconnected.\n", stderr)
        exit(0)
    }

    // MARK: - IOBluetoothRFCOMMChannelDelegate

    func rfcommChannelData(_ rfcommChannel: IOBluetoothRFCOMMChannel!,
                           data dataPointer: UnsafeMutableRawPointer!,
                           length dataLength: Int) {
        Darwin.write(STDOUT_FILENO, dataPointer, dataLength)
    }

    func rfcommChannelClosed(_ rfcommChannel: IOBluetoothRFCOMMChannel!) {
        restoreTerminal()
        fputs("\nConnection closed by remote.\n", stderr)
        exit(0)
    }
}

// --- Main ---
guard CommandLine.arguments.count > 1 else {
    fputs("Usage: bt-shell <bluetooth-address> [channel]\n", stderr)
    fputs("  address:  Bluetooth address (XX:XX:XX:XX:XX:XX)\n", stderr)
    fputs("  channel:  RFCOMM channel (default: 1)\n", stderr)
    fputs("\nExample: bt-shell A4:B1:C1:D7:EC:9E\n", stderr)
    exit(1)
}

let address = CommandLine.arguments[1]
let channelID: UInt8 = CommandLine.arguments.count > 2
    ? UInt8(CommandLine.arguments[2]) ?? 1 : 1

let client = RFCOMMClient()
client.connect(address: address, channelID: channelID)
