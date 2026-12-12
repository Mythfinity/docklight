# Docklight

Control the RGB underglow of a **Razer Thunderbolt 4 Dock Chroma** from your Mac. Adjust brightness, choose an effect or set the 12 zones individually. Docklight talks to the dock over USB and runs locally without a separate driver, account or network connection.

**[Download Docklight 1.0 for Apple silicon](https://github.com/Mythfinity/docklight/releases/download/v1.0.0/Docklight-1.0-macOS-arm64.zip)** · [Release notes and checksums](https://github.com/Mythfinity/docklight/releases/tag/v1.0.0) · [Build from source](#build-from-source)

## Install

The download requires **macOS 14 or later on Apple silicon**. Docklight supports one connected Thunderbolt 4 Dock Chroma with USB ID `1532:0F21`. See [tested hardware](docs/development.md#tested-hardware) for details.

1. Extract the ZIP and drag **Docklight.app** into **Applications**.
2. Connect the dock and open Docklight. Look for **Connected** and the firmware version.
3. For a steady light, choose **Solid** and click a color. For darkness, use the upper-right switch. The dock's other functions stay available.

The download is ad hoc signed. Apple has not notarized it. If macOS blocks the downloaded copy, [build it locally](#build-from-source).

## Using the app

<p align="center">
  <img src="docs/zones.png" width="370" alt="Docklight's Zones panel showing 12 square zone buttons above the hex field and round color presets. Zone 1 is selected.">
</p>

The slider adjusts brightness from 1% to 100%. Changes apply automatically. For an exact color, enter six hex digits such as `23EDBD` and press **Return**. You can also click a round preset or open the macOS color picker beside the hex field.

| Effect | Controls |
| --- | --- |
| Solid | Pick one steady color. |
| Breathing | Pulse one color or enable **Two colors** and set **First** and **Second**. |
| Spectrum | Cycle through colors automatically. |
| Wave | Choose **Forward** or **Reverse**. |
| Starlight | Pick one or two colors and a speed from 1 to 3. |
| Zones | Select a square in the top row, then choose its color below. Repeat for other zones. |

**Switching to Zones sends all 12 colors at once.** The dock reports the active effect but cannot return individual zone colors. Docklight uses the last layout saved on this Mac, or a default gradient on first use. If you created a layout in another app, switching to Zones can replace it. The preview illustrates the effect. Physical zone positions and animation timing may differ.

### Menu bar and restore

Close the window to keep Docklight available in the menu bar. From there, you can toggle lighting, select an effect or choose **Open Docklight…**. Choosing an effect from the menu also turns the light on. Press **⌘Q** to quit.

**Restore on launch, wake and reconnect** is off by default. With it off, Docklight reads the dock's current settings when it connects. Enable it to save your current selection and reapply the last saved settings on launch, wake or reconnect. Leave Docklight running for wake and reconnect. It does not add itself to login items.

## Troubleshooting

| Symptom | What to try |
| --- | --- |
| Docklight can't find the dock | Check the [USB ID](docs/development.md#check-the-usb-connection) and connect only one matching dock. Click the circular arrow to reconnect. |
| The controls are dimmed | Wait for **Connected**, then turn on the upper-right switch. |
| The dock is busy, reports a different setting or returns a USB error | Quit other lighting apps and click **Retry**. Check the active effect before repeating your change. |
| A setting changes back after wake | Turn off **Restore** before reconnecting if you want to keep the current hardware setting. **Retry** and the circular arrow also honor Restore. |

If the problem persists, [open an issue](https://github.com/Mythfinity/docklight/issues/new) with your macOS version, Mac chip, dock firmware, steps to reproduce and the exact message. Omit serial numbers and unrelated USB device details.

## Build from source

On a Mac with Xcode and Git installed, run the following in Terminal.

```sh
git clone https://github.com/Mythfinity/docklight.git
cd docklight
./build.sh
open build/Docklight.app
```

The script compiles for the current Mac architecture and verifies the local signature. To install, quit Docklight and drag `build/Docklight.app` into Applications.

## Contributing

See the [developer guide](docs/development.md) for the source layout, USB protocol, offline tests and optional hardware checks. Include test results with your pull request and mention any hardware behavior you could not verify.

## License

[MIT](LICENSE). Docklight is an independent project and is not affiliated with Razer.
