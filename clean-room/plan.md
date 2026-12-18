# Windows clean-room validation plan

Windows already opens ordinary pointer and keyboard HID collections exclusively. Keep that inbox driver in place. A separate consumer-control collection is shared in Windows, but its presence, accessibility and behavior have not been established for any of these models. A vendor-defined collection also does not establish support by itself.

For each physical variant, confirm its exact connection mode rather than inferring it from a product name:

- Magic Keyboard (2015): model and connection not yet physically verified.
- Magic Keyboard with Numeric Keypad (2017): model and connection not yet physically verified.
- Magic Keyboard (2021): model and connection not yet physically verified.
- Magic Keyboard with Touch ID (2021): model and connection not yet physically verified.
- Magic Keyboard with Touch ID and Numeric Keypad (2021): model and connection not yet physically verified.
- 2024 USB-C variants: model and connection not yet physically verified.

1. Confirm baseline typing with the Windows inbox driver. Record the Windows version, model candidate and connection mode.
2. Collect only top-level collection usage page/usage, access category and reported input/output/feature lengths. Do not retain paths, addresses, serials, descriptor dumps or input payloads. Treat absent or inaccessible metadata as unknown.
3. Preserve standard input. Validate Fn and media controls separately from that standard behavior. If a distinct accessory collection isn't exposed, don't infer a user-mode replacement is feasible. Touch ID is explicitly out of scope.
4. Qualification for any future driver needs its own physical-model tests, most importantly reconnect and suspend/resume behavior. Simulated descriptors or metadata inventory do not prove that a new driver works and this prototype installs nothing.

References: [Windows system collection access](https://learn.microsoft.com/en-us/windows-hardware/drivers/hid/top-level-collections-opened-by-windows-for-system-use) and [HID capability metadata](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/hidpi/ns-hidpi-_hidp_caps).
