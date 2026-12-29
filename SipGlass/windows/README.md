# SipGlass

A small, per-pixel transparent desktop water reminder for Windows 10 (version 1607 or later) and Windows 11, x64. Start the executable once at the beginning of your work session. Running it again reveals the existing widget. The program does not register itself to start at sign-in.

## Using the widget

- Drag the glass to move it. Click the glass or the three dots for the menu. Right-click works anywhere on the widget.
- The initial interface is Persian. Choose **English** in the menu to switch.
- The glass drains as the countdown runs. The level represents the time left until the reminder. The daily total counts acknowledgements only.
- Hover to log a drink early, pause, resume, or open settings. Logging starts a new interval. At the reminder, choose **I drank** or **In 5 min**.
- **Test reminder in 10 seconds** replaces the current countdown once. The next regular interval stays the same. The test is available during an active session.
- Reminders start at 30 minutes. Settings accept 1 through 120 minutes. Sound uses the Windows system chime and follows your sound settings. An unanswered reminder stays visible and repeats the chime at the next regular interval.
- The work schedule is optional. Set local times in 24-hour format. The days identify when the shift starts, including overnight shifts. A new shift starts a fresh interval. Outside the chosen hours the glass rests and reminders stop.
- Hiding the glass keeps the timer running. A reminder shows the glass again without taking keyboard focus. Click the drop near the taskbar clock to bring it back early. Exit from the right-click menu to stop reminders.
- Position, preferences, the current local date and today's count are saved in `%LOCALAPPDATA%\SipGlass\preferences.ini`. Removing this file while the app is closed resets the widget. No account, network connection or administrator privileges are required.

## Building and testing

The executable includes the images and the settings dialogs. The pre-rendered art files are provided so rebuilding does not require a separate art toolchain.

With Zig 0.14.1 on PATH, run `sh build.sh` in this folder. Under Windows the equivalent commands from a command prompt are

```bat
if not exist build mkdir build
zig rc -c 65001 -fo build\sip.res sip.rc
zig cc -target x86_64-windows-gnu -std=c11 -Wall -Wextra -Werror -O2 -s -municode -Wl,--subsystem,windows sip.c build\sip.res -luser32 -lshell32 -lgdi32 -lole32 -lcomctl32 -o build\SipGlass.exe
```

The software renderer and the time model are shared with the portable tests. After building, run `sh checks/run.sh` on Linux with GCC, ImageMagick 7, Python 3 and pefile installed. The tests cover schedules, timer transitions, localized input, rendering, hit targets and Windows resources. They do not exercise an actual Windows desktop.

To change the artwork, edit `art/draw.mjs` and run `node art/draw.mjs` before rebuilding. This optional step uses Inkscape, ImageMagick 7 and the Inter and Noto Sans Arabic fonts in regular and bold weights. The timer text and the glass graphics are stored as rendered layers in the atlas.

The included Windows build is unsigned.
