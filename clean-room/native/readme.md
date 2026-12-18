# Native metadata-only collection probe

This is a clean-room diagnostic, not a driver or input reader. It checks documented HIDClass devnode IDs against the Apple product candidate list. Only then can it open the explicitly selected family with zero read/write permissions for usage and report-length metadata. It confirms the handle's vendor and product IDs; no serial, interface path, descriptor bytes, input, output or feature reports are printed or read. No changes are made to Windows or any device.

The CMake build includes 20 portable compile-time synthetic classifier assertions. Windows CI compiles and links the probe on x64 and ARM64 but does not execute it. The [ARM64 job](https://github.com/supermarsx/magickeyboard/actions/runs/50225710388/job/154903601663) verifies the PE machine field rather than relying on the runner label. That check does not establish ARM64 device pairing or feature support. The native executable intentionally requires either `--mouse` or `--keyboard`; a real-device metadata run would be a separate opt-in check.

Bluetooth service IDs alone do not identify top-level HID collections. The probe does not parse opaque interface paths or fall back from a TLC to its parent's identity. No match is inconclusive, and candidate labels do not imply that gestures, Fn, Touch ID, scrolling, or media controls work. Report lengths are capability metadata, not report contents, and include report-ID overhead as documented by Microsoft.

- [Windows HID architecture and metadata-only access](https://learn.microsoft.com/en-us/windows-hardware/drivers/hid/hid-architecture)
- [HIDClass collection hardware ID format](https://learn.microsoft.com/en-us/windows-hardware/drivers/hid/hidclass-hardware-ids-for-top-level-collections)
- [Capability fields](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/hidpi/ns-hidpi-_hidp_caps)
