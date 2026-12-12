# Docklight

Control the RGB underglow of a **Razer Thunderbolt 4 Dock Chroma** from a Mac. Docklight talks to the dock over USB using IOKit. It runs locally without a driver, account or network connection.

- Turn lighting on or off and adjust brightness from the main window.
- Choose Solid, Breathing, Spectrum, Wave, Starlight or a custom 12-zone layout.
- Switch effects from the menu bar and optionally restore your settings after wake or reconnect.

## Install

[Download Docklight for Apple silicon](https://github.com/Mythfinity/docklight/releases/latest). Extract the ZIP, drag **Docklight.app** into Applications and open it. This build is ad hoc signed and has not been notarized by Apple. If macOS blocks the downloaded app, [build it locally](#build-from-source).

Docklight targets macOS 14 or newer and one connected dock with USB ID `1532:0F21`. It was tested on Apple silicon with macOS 27.2.1 and dock firmware 1.0. Other Razer models are outside the current scope.

## Using the app

Open Docklight.app. The upper right switch turns the underglow off or on. The slider adjusts brightness. Changes apply automatically. Choose Solid, Breathing or Starlight to use color presets, the system color picker or a six-digit RGB hex value followed by Return. For Zones, choose one of the twelve swatches in the top row, then choose its color below. The preview illustrates the selected effect. The physical mapping of the numbered zones and the timing of the animations may differ.

Closing the window keeps the app available in the menu bar. Click the Docklight icon there to change effects or reopen the window. Press Command-Q to quit. The app does not add itself to login items.

By default Docklight reads the active lighting when opened. Enable Restore to reapply your last saved selection on launch and when the Mac wakes or the dock reconnects while the app is running. Preferences live in the local macOS defaults domain `local.docklight.tb4`. The dock responds to a query for its active effect and brightness but does not return custom pixel values. The Zones editor therefore uses locally saved colors or a default gradient. The first zone edit sends all 12 colors.

If a change fails, close other lighting controllers and click Retry. The circular arrow reconnects and reads the dock, or reapplies the saved profile if Restore is enabled. Docklight targets only the lighting interface. The dock's USB, network, display and power functions remain under macOS control.

## Build from source

On a Mac with Xcode and Git installed, run the following in Terminal.

```sh
git clone https://github.com/Mythfinity/docklight.git
cd docklight
./build.sh
open build/Docklight.app
```

The script compiles for the current Mac architecture and verifies the local signature. To install, quit Docklight and drag `build/Docklight.app` into Applications.

## Tests

Run the offline packet and profile checks from the repository root.

```sh
mkdir -p build
swiftc Dock.swift Tests.swift -o build/docklight-tests
./build/docklight-tests
```

**Optional hardware test** — quit Docklight and other lighting apps first. Running `./build/docklight-tests --device` temporarily changes the physical LEDs, including a custom zone pattern. It starts only when the dock reports Spectrum at full brightness and attempts to restore that setting afterward. If interrupted, select Spectrum and set brightness to 100% in the app.

## Protocol

Dock.swift implements a 90-byte HID feature report with transaction ID 0x1F, an XOR checksum and a delay before reading the reply. Each change checks the response and reads back the applicable mode or brightness. The dock acknowledges a custom frame, but individual zone colors cannot be verified electronically. Controller.swift serializes access and coalesces rapid edits. It listens for matching devices and Mac wake events.

Protocol references include the OpenRazer [accessory driver](https://github.com/openrazer/openrazer/blob/master/driver/razeraccessory_driver.c), [effect definitions](https://github.com/openrazer/openrazer/blob/master/driver/razerchromacommon.c) and [device list](https://github.com/openrazer/openrazer/blob/master/daemon/openrazer_daemon/hardware/accessory.py). Docklight is an independent Swift implementation. It does not bundle OpenRazer and is not affiliated with Razer.

## License

[MIT](LICENSE)
