# SipGlass for Mac

A small AppKit menu bar app for Intel and Apple Silicon Macs. The deployment target is macOS 11.0. It uses a transparent floating panel and draws a clock, water level, straw and ice without taking keyboard focus when an alert appears.

## Using the app

Unzip the package. Move SipGlass.app to Applications and open it. The app stays in the menu bar with a droplet icon. Click it or the glass for controls. Choose **English** to change the initial Persian interface. Drag the glass to move it. Hover over it for quick actions.

The interval starts at 30 minutes. Choose any value from 1 to 120 minutes in Settings. The "Test reminder in 10 seconds" action replaces the next countdown once. At the reminder, choose **I drank** or **In 5 min**. Acknowledgements count drinks for the current day. The glass level shows remaining time.

The optional schedule accepts a 24-hour start and end time in local time. A selected weekday is the day a shift begins, including overnight shifts. Outside your shift the glass rests and alerts stop. The app needs to be running for reminders. It does not add a login item.

The app stores preferences, window position and the current day's count in macOS user defaults under app.sipglass.desktop. No account, network connection or accessibility access is needed.

## Build on macOS

The included application was cross-compiled from Objective-C and C using Zig's Clang toolchain and ad hoc signed with apple-codesign. It has no Developer ID certificate or Apple notarization. It has not been launched on a physical Mac. Use the Apple support page on opening apps safely for any launch warnings.

https://support.apple.com/en-ca/102445

To make a fresh build on a Mac with Xcode command line tools, run `sh build-mac.sh` in this directory. It uses Apple's native Cocoa framework and checks the local ad hoc signature with codesign. The output goes into the build folder. The source contains no login item, shell integration or network service.

## Components and checks

- SipGlass.m handles AppKit window events, the menu bar, settings, sound and user defaults.
- desktop.h maps local dates, coordinates and display sizes.
- model.h handles reminders, snooze, pause, work shifts and localized numeric input.
- draw.h and atlas.h provide the shared software renderer. The prepared files in Resources are sufficient to build the application.
- The optional artwork scripts run with Node.js, Inkscape, ImageMagick 7, Inter and Noto Sans Arabic. Run `node art/draw.mjs` and `node art/pack.mjs` in that order to regenerate.
- `sh checks/run.sh` runs portable C tests with a C compiler, undefined-behavior sanitizer, Python 3 and ImageMagick 7. The checks include both languages, day rollover, all 120 choices of interval, overnight shifts, button coordinates and every pixel of the decoded image atlas.
- `python3 checks/verify_bundle.py ../SipGlass.app` checks the structure and ad hoc integrity data of the distributed bundle. It does not perform a Developer ID or Gatekeeper assessment.
