# SipGlass

A floating water reminder for Windows and macOS. The glass drains as the countdown runs. When the glass is empty, log a drink or snooze for five minutes. Drag it away from your work, or hide it until the next reminder.

![SipGlass countdown and five-minute snooze in Persian](docs/SipGlass.png)

## Download version 1.0

| Platform | Download | Start |
| --- | --- | --- |
| Windows 10 (1607+) and 11, x64 | [SipGlass-Windows.zip](downloads/SipGlass-Windows.zip?raw=true) | Extract the ZIP and open `SipGlass.exe`. |
| macOS 11+, Intel and Apple Silicon | [SipGlass-macOS.zip](downloads/SipGlass-macOS.zip?raw=true) | Extract the ZIP and move `SipGlass.app` to Applications. |

The Windows executable is unsigned. The Mac build has a local ad hoc signature and lacks Apple notarization. The native interfaces and sounds still need testing on physical devices. [Download checksums](downloads/SHA256SUMS)

## Quick start

1. Click the glass or its three dots. Choose **English** to switch from the default Persian interface.
2. Choose **Test reminder in 10 seconds** to try the alert. The regular interval stays at 30 minutes.
3. In **Settings**, choose 1 to 120 minutes and turn sound on or off. To limit reminders to work hours, select the days each shift starts. Overnight schedules are supported.
4. Hover over the glass for quick controls. Use the drop in the Windows system tray or Mac menu bar to bring back a hidden glass.

The glass indicates time left. The daily counter tracks how often you log a drink. Both apps run offline and keep settings on your computer.

## راهنمای فارسی

لیوان زمان باقی‌مانده تا یادآوری را نشان می‌دهد. برای تنظیم ساعت کاری، فاصلهٔ یادآوری یا صدا، روی سه‌نقطه بزن. با «آب خوردم» شمارش از اول شروع می‌شود و با «۵ دقیقه بعد» یادآوری به تعویق می‌افتد.

[راهنمای ویندوز](docs/Windows-FA.txt) · [راهنمای مک](docs/macOS-FA.txt)

## Source and checks

Each platform folder matches the source in its downloadable archive. The platform guides include build instructions and tests for scheduling, rendering and package integrity.

- [Windows source and build instructions](windows/README.md)
- [macOS source and build instructions](macos/README.md)
