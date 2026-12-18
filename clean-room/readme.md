# Clean-room Windows HID inventory

This is a read-only device inventory prototype, not a driver or installer.
It enumerates the currently present Windows PnP mouse, keyboard, HID and Bluetooth
device classes and reports only matched Apple vendor/product IDs and
short model candidates. It does not expose serials, full device paths, or
friendly names; read key or pointer reports; remap input; pair devices;
install drivers; or change the registry.

On a Windows system with the built-in PnPDevice cmdlets:
```powershell
.\inventory.ps1 -Family Keyboard
```

Standard HID identifiers and classic Bluetooth HID descriptors using the USB-IF Apple vendor ID only identify candidates. BLE, generic Bluetooth services, and radio manufacturer IDs are not inferred. A blank result is not
proof that the device is absent or unsupported: Windows may present a
different hardware-ID format or USB/Bluetooth collection. A match is not
proof of native touch, Fn, or consumer control functionality. Transport
and version have to be checked on the actual device separately.

`inventory.test.ps1` uses constructed rows and then invokes the real command
entry point with both Windows PnP commands mocked. No physical device is
needed to run those tests; passing them is not physical validation.

- [Microsoft Bluetooth hardware ID formats](https://learn.microsoft.com/en-us/windows-hardware/drivers/bluetooth/installing-a-bluetooth-device)
- [Microsoft Bluetooth vendor ID sources](https://learn.microsoft.com/en-us/windows/win32/properties/props-system-deviceinterface-bluetooth-vendoridsource)
- [Microsoft HID client driver architecture](https://learn.microsoft.com/en-us/windows-hardware/drivers/hid/keyboard-and-mouse-hid-client-drivers)
- [Upstream Linux hardware ID reference](https://github.com/torvalds/linux/blob/master/drivers/hid/hid-ids.h) for vendor/product ID facts only; no driver code imported.

Next milestone: follow the [physical validation plan](plan.md) for opt-in manual inventory on exact physical variants and
connection types, preserving normal Windows input. No legacy Apple binary
used in this prototype, no installer or release.
