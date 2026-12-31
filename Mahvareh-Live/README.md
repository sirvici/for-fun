# Mahvareh Live

An independent English-language Roku app for browsing live TV and radio, watching selected on-demand titles and playing personal media from a computer. Version 2.0, build 2 is a **development build**.

[Download the Roku ZIP](https://github.com/sirvici/for-fun/raw/refs/heads/main/Mahvareh-Live/downloads/Mahvareh-Live-Roku.zip) · [Roku submission checklist](ROKU-SUBMISSION.md) · [Download checksums](downloads/SHA256SUMS.txt)

![Simulated Persian TV guide with 348 listings, category navigation and remote shortcuts](artwork/guide-preview.png)

## Install on a Roku for testing

1. Use a Roku with [developer mode enabled](https://developer.roku.com/dev/docs/development-setup). Connect the Roku and computer to the same trusted network. Installing an app in the developer slot replaces any previous sideload there.
2. Download **Mahvareh-Live-Roku.zip** using the link above. Keep it compressed. GitHub's **Code → Download ZIP** contains the entire repository and cannot be installed.
3. On the computer, open the Roku's local developer address. Sign in to the device, select **Installer → Upload**, choose the Roku ZIP and select **Install** or **Replace**.
4. Use the arrow keys to browse, **OK** to play, **Back** to return and **Star** to save a favorite in the guide. Use **Replay** in the guide to search. Open a World TV directory to search inside it.

The single Roku download includes the guide, video and radio players, and the Movies and Episodes shelves. For public distribution, [follow the submission checklist](ROKU-SUBMISSION.md) before signing a release.

## What's in this GitHub build

| Section | Bundled listings |
| --- | --- |
| Persian TV | 348 channels across live genres, including 55 in Movies & Series |
| World TV | 193 directories covering countries, categories and a global index |
| Radio | 58 stations |
| Movies | 8 selected films |
| Episodes | 18 selected serial episodes |

The snapshot contains 10,996 distinct live addresses, including alternate sources. This is a count of links, not verified working channels. Two directories, Guernsey and Reunion, depend on a successful online refresh. Hosts can change streams, restrict them by country or use an incompatible format. The [source notes](roku/NOTICE.txt) identify the listings and the Internet Archive selections. There is no complete TV season archive or bundled broadcast media.

The public copy omits query-bearing and credential-like addresses and entries marked as mature in the source snapshot. The app still refreshes playlists from third parties at runtime. Filtering the packaged data does not establish distribution rights or guarantee what will be available later.

## Optional computer companion

Use **Mahvareh Home** only for personal files and eligible recordings. Download **one** version for your computer and extract it there. The computer program is separate from the Roku and the Developer Dashboard.

| Computer | Download |
| --- | --- |
| Windows, Intel or AMD 64-bit | [Mahvareh-Home-Windows.zip](https://github.com/sirvici/for-fun/raw/refs/heads/main/Mahvareh-Live/downloads/Mahvareh-Home-Windows.zip) |
| Mac, Intel | [Mahvareh-Home-Mac-Intel.zip](https://github.com/sirvici/for-fun/raw/refs/heads/main/Mahvareh-Live/downloads/Mahvareh-Home-Mac-Intel.zip) |
| Mac, Apple silicon | [Mahvareh-Home-Mac-Apple-Silicon.zip](https://github.com/sirvici/for-fun/raw/refs/heads/main/Mahvareh-Live/downloads/Mahvareh-Home-Mac-Apple-Silicon.zip) |
| Linux, Intel or AMD 64-bit | [Mahvareh-Home-Linux.zip](https://github.com/sirvici/for-fun/raw/refs/heads/main/Mahvareh-Live/downloads/Mahvareh-Home-Linux.zip) |

Run the extracted program. On Roku, select **Recordings → Pair computer** and enter the address and PIN shown on the computer. Keep both devices on a trusted home network. Home uses local HTTP on TCP port 9734. Keep the pairing code private and leave the port closed to the internet. The desktop executables are unsigned.

Only record material you have permission to save. Recording works with a subset of unencrypted streams and stops after one hour or about 4 GiB, whichever comes first. See [setup, supported formats and controls](home/START-HERE.txt). The ZIP's `Source/companion` directory corresponds to [home/companion](home/companion) in this repository.

## Build and test

Run from the `Mahvareh-Live` directory.

```sh
# Python 3.9+ with the standard library
python3 tools/build.py

# Optional development checks with Node.js and npm
npm install
npm test

# Optional computer companion with Go 1.23+ and FFprobe for tests
cd home/companion
go test -buildvcs=false -v .
go build -buildvcs=false -o Mahvareh-Home .
```

On Windows choose `Mahvareh-Home.exe` for the Go output. The Python script checks file paths, image sizes, XML and catalog structure, then creates the sideload ZIP in `downloads/`. It cannot sign a Roku package. The simulated tests exercise guide and player behavior with stand-ins for device objects. The Go test uses local synthetic fixtures. Neither suite certifies live streams or device performance.

This project is independent of Mahvareh Online, Roku and the broadcasters. Use only content and services you are authorized to access. Public links confer no rights to republish programming, music, brand names or artwork.
