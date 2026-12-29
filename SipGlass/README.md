# SipGlass

SipGlass is a floating water reminder for Windows and macOS. The glass empties as the timer counts down. When **Water break** appears, choose **Log water** to restart the timer or **In 5 min** to snooze.

![An 18-minute countdown and the Water break reminder with Log water and In 5 min buttons](docs/SipGlass.png)

## Download SipGlass 1.0.1

| Platform | Download | Getting started |
| --- | --- | --- |
| Windows 10 (1607+) and 11, x64 | [SipGlass-Windows.zip](downloads/SipGlass-Windows.zip?raw=true) | Extract the ZIP and open `SipGlass.exe`. [Windows guide](docs/Windows.txt) |
| macOS 11+, Intel and Apple Silicon | [SipGlass-macOS.zip](downloads/SipGlass-macOS.zip?raw=true) | Extract the ZIP, move `SipGlass.app` to Applications and open it. [Mac guide](docs/macOS.txt) |

If you are upgrading, quit the running copy before replacing it. Both apps open in English and keep your saved reminder settings.

The Windows build is unsigned. The Mac build has an ad hoc signature and no Apple notarization. Both builds were cross-compiled. Native desktop behavior and sound still need testing on Windows and macOS. [SHA-256 checksums](downloads/SHA256SUMS)

## Set up reminders

1. Click the glass or the three dots. Choose **Test reminder in 10 seconds** to see the alert once. The default interval is 30 minutes.
2. Open **Settings** to set an interval of 1 to 120 minutes and turn sound on or off.
3. For reminders during your shift, enable **Only remind me during work hours**. Use 24-hour local times and select the days your shift starts. For a Monday night shift ending Tuesday morning, select Monday.
4. Drag the glass to move it. Hover over it to log a drink early, pause or resume. If you hide it, the next reminder brings it back. Use the drop icon in the Windows system tray or Mac menu bar to show it sooner.

The daily counter tracks each time you select **Log water** and resets at local midnight. SipGlass works offline and saves settings on your computer. Keep it running while you work.

## Source and tests

Each ZIP includes the corresponding source and build instructions.

- [Windows](windows/README.md)
- [macOS](macos/README.md)
