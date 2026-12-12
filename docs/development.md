# Developing Docklight

[Install and use Docklight](../README.md) · [Build from source](../README.md#build-from-source) · [Run tests](#tests)

## Tested hardware

Docklight 1.0 was tested on an Apple silicon Mac running macOS 27.2.1 with a Razer Thunderbolt 4 Dock Chroma, USB `1532:0F21`, firmware 1.0. The deployment target is macOS 14. Other macOS versions, Intel Macs and other dock models were not part of this test.

| Check | Result for 1.0 |
| --- | --- |
| USB connection | The app launched from Applications and read the dock firmware, effect and brightness. |
| Built-in effects | The dock confirmed Solid, Breathing, Spectrum, both Wave directions, Starlight and lighting off. |
| Brightness | The app set Solid to 48% brightness and read the same settings after a manual reconnect. |
| Zones | The dock acknowledged the 12-color frame and reported custom mode. Individual RGB values and the physical order of the zones remain unverified. |
| Wake and cable reconnect | Automatic restoration after sleep or physical reconnection remains unverified. |
| Distribution | A clean build matched the installed app. The public ZIP passed its checksum and signature checks. |

## Check the USB connection

List the matching HID interface without changing the lighting.

```sh
hidutil list --matching '{"VendorID":5426,"ProductID":3873}'
```

Look for one device with vendor `0x1532`, product `0x0F21`, usage page 12 and usage 1. The command uses decimal IDs. Leading zeros may be omitted in the output. Docklight also checks for a 90-byte feature report and refuses to choose between multiple matching devices.

## How a change reaches the dock

1. [Panel.swift](../Panel.swift) and [App.swift](../App.swift) send edits from the window and menu bar to the same controller. [Preview.swift](../Preview.swift) draws the on-screen lighting independently of the USB transport.
2. [Controller.swift](../Controller.swift) waits 85 ms after an edit, so rapid changes replace unsent work. The connection actor serializes USB access. A generation counter keeps older replies from updating newer UI state.
3. [Dock.swift](../Dock.swift) compares the requested profile with the last known state, sends changed settings and checks the replies. A failed write clears the cached hardware state so a later write can resend the profile.
4. The controller saves successful changes in the macOS defaults domain `local.docklight.tb4`. The `lighting` key holds the encoded profile, including all 12 zone colors. The `restore` key controls whether to reapply it when connecting. There is one local profile across matching docks.

### USB protocol

Docklight uses HID feature report ID 0. Each 90-byte packet carries transaction ID `0x1F`, up to 80 payload bytes and an XOR checksum at byte 88 covering bytes 2 through 87. The app waits 40 ms before reading a reply. For a busy status or a failed packet validation, it can read the reply up to three times without resending the command.

| Operation | Group | Command |
| --- | --- | --- |
| Read firmware | `0x00` | `0x81` |
| Read active effect | `0x0F` | `0x82` |
| Set effect or turn lighting off | `0x0F` | `0x02` |
| Write 12 RGB values | `0x0F` | `0x03` |
| Read brightness | `0x0F` | `0x84` |
| Set brightness | `0x0F` | `0x04` |

**Read the live effect when checking a write.** The stored effect can still be Spectrum while a custom frame is active. Docklight selects the live bank for custom mode, then sends one frame covering columns 0 through 11. The reply confirms the mode only. To verify the colors, inspect the LEDs directly.

The independent Swift implementation draws on OpenRazer's [accessory driver](https://github.com/openrazer/openrazer/blob/master/driver/razeraccessory_driver.c), [effect definitions](https://github.com/openrazer/openrazer/blob/master/driver/razerchromacommon.c) and [device list](https://github.com/openrazer/openrazer/blob/master/daemon/openrazer_daemon/hardware/accessory.py).

## Tests

### Offline checks

Run from the repository root. No dock is required.

```sh
mkdir -p build
swiftc Dock.swift Tests.swift -o build/docklight-tests
./build/docklight-tests
```

[Tests.swift](../Tests.swift) checks packet validation, effect encoding and decoding, and invalid zone counts. Expect `Packet and profile tests passed`.

### Optional hardware test

**This test changes the physical LEDs.** It cycles through effects, sends a custom layout and briefly turns lighting off. Record any custom layout you want to keep before switching away from it. The test can only restore Spectrum at full brightness.

1. Set the dock to **Spectrum**, lighting on, at **100%**. Quit Docklight and any other lighting controllers.
2. Run `./build/docklight-tests --device` after compiling the offline checks above.
3. Look for `Original profile restored`. A message beginning with `Skipping writes` means the dock did not report the required starting state. The offline checks alone can still pass.
4. If interrupted, reopen Docklight and manually select Spectrum at 100%, or restore your preferred settings.

For changes to reconnect handling, test with **Restore** both off and on. Check manual reconnect, sleep and wake, and a physical reconnect separately. Before unplugging a dock, eject attached storage and account for displays and network connections that use it.

## Verify the release archive

Download the app ZIP and `SHA256SUMS.txt` from the [1.0 release](https://github.com/Mythfinity/docklight/releases/tag/v1.0.0) into the same empty folder. Run these commands there.

```sh
shasum -a 256 -c SHA256SUMS.txt
ditto -x -k Docklight-1.0-macOS-arm64.zip extracted
codesign --verify --deep --strict --verbose=2 extracted/Docklight.app
```

The checksum compares the ZIP with the published digest. The signature check verifies the app bundle's integrity. Docklight 1.0 uses an ad hoc signature and has no Apple notarization.
