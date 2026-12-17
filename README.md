# sdl3-sinput-probe

A headless, gamepad-only build of [SDL3](https://github.com/libsdl-org/SDL) plus `sdl3probe`, a small tool that
prints what SDL3 sees of a gamepad. It started as a way to test [SInput](https://github.com/HandHeldLegend/SInput-HID)
gamepads over Bluetooth LE on a Raspberry Pi, where the distro's SDL3 is too old (Debian trixie ships 3.2.10; the
SInput HIDAPI driver arrived in 3.4.0). It now builds for the common desktop platforms too, so the same probe can
compare how SDL sees one device on Linux, macOS and Windows.

- **Pinned:** SDL 3.4.22, with the source tarball's sha256 checked before building.
- **Patched (Linux only):** the trixie builds apply `patches/*.patch` to the SDL source before building. Currently
  `0001-linux-evdev-sysfs-leds-player-battery.patch`: SDL's evdev backend drives the kernel driver's RGB and player
  LEDs (LED class in sysfs) and reads its `power_supply` battery, as SDL's HIDAPI driver does over hidraw. The
  macOS and Windows builds are the plain release.
- **Self-contained:** each archive unpacks anywhere and installs nothing system-wide. `sdl3probe` finds the SDL
  library next to it (`$ORIGIN/../lib` on Linux, `@executable_path/../lib` on macOS, the same `bin/` folder on
  Windows) and otherwise needs only what the OS ships.
- **Headless:** no video, audio, X11 or Wayland. Joystick, gamepad, haptic, HIDAPI, sensor and power only.

## Platforms

| Archive | For | Built on | Tested with a device |
|---|---|---|---|
| `sdl3-3.4.22-trixie-arm64.tar.gz` | Raspberry Pi 3/4/5 (64-bit Raspberry Pi OS), other arm64 Linux with glibc ≥ 2.38 | `ubuntu-24.04-arm` | ✅ Pi 3B+ |
| `sdl3-3.4.22-trixie-amd64.tar.gz` | x86-64 Linux with glibc ≥ 2.38 | `ubuntu-24.04` | ✅ Ubuntu |
| `sdl3-3.4.22-macos-universal.tar.gz` | macOS 11+, Apple silicon and Intel (both in one binary) | `macos-15` | ✅ Apple silicon, both slices |
| `sdl3-3.4.22-macos-arm64.tar.gz` | macOS 11+, Apple silicon only | `macos-15` (split from universal) | ✅ |
| `sdl3-3.4.22-macos-x64.tar.gz` | macOS 11+, Intel only | `macos-15` (split from universal) | ✅ under Rosetta; CI runs it on `macos-15-intel` |
| `sdl3-3.4.22-windows-x64.zip` | Windows 10/11 x64 (also runs on Windows on Arm) | `windows-2025`, MSVC | not yet |
| `sdl3-3.4.22-windows-arm64.zip` | Windows 11 on Arm | `windows-11-arm`, MSVC | not yet |

Every archive has the same layout: `sdl3-3.4.22/bin/sdl3probe[.exe]`, the SDL library in `lib/` (Windows: `SDL3.dll`
in `bin/`), headers in `include/`. CI runs each probe it builds, checks what each one links against (Linux: no
glibc newer than 2.41; macOS: only system frameworks, both slices present; Windows: no VC++ runtime DLL, since the
probe links the CRT statically and SDL uses none), and publishes all of them on a `v*` tag.

## Get it

Download the archive for your platform from [Releases](../../releases) and check it against `SHA256SUMS`:

```sh
# Linux, macOS
sha256sum -c SHA256SUMS --ignore-missing        # macOS: shasum -a 256 -c SHA256SUMS --ignore-missing
mkdir -p ~/sdl3 && tar -C ~/sdl3 -xzf sdl3-3.4.22-trixie-arm64.tar.gz
~/sdl3/sdl3-3.4.22/bin/sdl3probe --wait 10
```

```powershell
# Windows
Get-FileHash sdl3-3.4.22-windows-x64.zip        # compare with SHA256SUMS
Expand-Archive sdl3-3.4.22-windows-x64.zip $HOME\sdl3
& $HOME\sdl3\sdl3-3.4.22\bin\sdl3probe.exe --wait 10
```

### Unsigned builds: macOS Gatekeeper, Windows SmartScreen

The release binaries are **not code-signed, and the macOS ones are not notarized**. The arm64 code carries only the
ad-hoc signature the linker gives every Apple-silicon binary. That matters only for a file that a browser
downloaded, which macOS tags with `com.apple.quarantine`. On such a file Gatekeeper refuses to run `sdl3probe` or
load `libSDL3.0.dylib` ("cannot be opened because Apple cannot check it for malicious software", or "could not
verify..."). Once you've checked the archive against `SHA256SUMS`, clear the tag on the unpacked folder:

```sh
xattr -dr com.apple.quarantine ~/sdl3/sdl3-3.4.22
```

Archives fetched with `curl`/`wget`/`gh release download` aren't tagged, and nor is anything you build yourself (see
below). Neither gets a Gatekeeper prompt.

On Windows, a downloaded zip carries the Mark of the Web, and SmartScreen may warn about the unsigned
`sdl3probe.exe`. Unblock the zip before extracting it (`Unblock-File sdl3-3.4.22-windows-x64.zip`, or Properties →
Unblock); a local build has no such mark.

## Build it yourself

All builds fetch the pinned SDL tarball over HTTPS and check its sha256. Output goes to `dist/` with a `.sha256` per
archive. `SDL_VERSION=3.4.20 SDL_SHA256=<sha256 of SDL3-3.4.20.tar.gz>` picks another SDL release on every
platform.

**Linux (Raspberry Pi OS / Debian trixie targets)**: needs podman or docker, on any host. The build runs in a
`debian:trixie` container, so the result runs on trixie's glibc. The arch you name runs natively on a host of that
arch (an Apple-silicon Mac builds arm64 natively through podman machine or Docker Desktop); other arches go through
qemu emulation and are much slower.

```sh
./build.sh arm64      # -> dist/sdl3-3.4.22-trixie-arm64.tar.gz
./build.sh amd64
```

**macOS**: needs the Xcode command line tools (`xcode-select --install`) and CMake 3.16 or later
(`brew install cmake`). Either an Apple-silicon or an Intel Mac builds all three archives (about 1½ minutes on an
M-series Mac):

```sh
./scripts/build-native.sh   # -> dist/sdl3-3.4.22-macos-{universal,arm64,x64}.tar.gz
```

**Windows**: needs [Git for Windows](https://gitforwindows.org/) (the build script runs in Git Bash), Visual
Studio 2022 or its Build Tools with the *Desktop development with C++* workload (add *MSVC ARM64 build tools* for
arm64), and CMake 3.16 or later on `PATH` (the one bundled with Visual Studio counts if its folder is on `PATH`).
No developer prompt is needed: CMake finds Visual Studio itself. From Git Bash:

```sh
./scripts/build-native.sh x64     # -> dist/sdl3-3.4.22-windows-x64.zip
./scripts/build-native.sh arm64   # -> dist/sdl3-3.4.22-windows-arm64.zip
SKIP_RUN=1 ./scripts/build-native.sh arm64   # cross-building on x64: can't run the arm64 probe there
```

## sdl3probe

```text
sdl3probe [--wait S] [--events S] [--rumble LO HI MS] [--led R G B] [--player N] [--no-hidapi] [--json]
```

It waits up to `--wait` seconds for a gamepad, then prints one `key=value` line per fact:

- `driver`: which SDL joystick backend owns the device, from the driver byte SDL puts in the joystick GUID
  (also printed, as `guid`). `hidapi` is SDL's own HID driver, the SInput one here. These mean SDL fell back to an
  OS backend: `evdev` on Linux; `iokit` or `mfi` (GameController.framework) on macOS; `rawinput`, `wgi`,
  `xinput`, `gameinput` or `dinput` on Windows. `virtual` is an SDL virtual joystick, and `other` a driver byte
  the probe doesn't know (check `guid`).
- name, path, VID/PID, gamepad type, connection, power and battery
- `cap.*`: rumble, trigger rumble, RGB/mono/player LED
- buttons and axes present, starting axis state (`state.*`), touchpads, accel/gyro and their rates, the mapping string

`--rumble`, `--led` and `--player` send those to the device. `--events S` prints input events for S seconds
(`ev t=<ms> button|axis|touch|sensor|power ...`, sensors throttled to 4 Hz). `--no-hidapi` turns off SDL's HIDAPI
drivers to compare with the OS path.

`--json` prints the same as JSON lines for a script to read: `{"fact": "driver", "value": "hidapi"}` per fact
(lists as arrays), `{"ev": "button", "t": 1187, "mono_ns": ..., "name": "a", "down": true}` per event, and
`{"fact": "listening", "value": 1}` when the event stream starts. `mono_ns` is the event's time on the system-wide
clock Python's `time.monotonic_ns()` reads, so a script can time an event from the command that caused it, or line
up two probes (one `--no-hidapi`) watching the same device. That clock is `CLOCK_MONOTONIC` on Linux,
`mach_absolute_time` (`CLOCK_UPTIME_RAW`) on macOS, and `QueryPerformanceCounter` on Windows, which Python uses
from 3.13 (older Pythons on Windows read `GetTickCount64`, which isn't comparable). SDL takes an evdev event's time
from the kernel, and a HIDAPI report's from when it read it (the probe reads every ~2 ms). In `--json` mode sensor
lines come only when a reading changes. SIGINT/SIGTERM end `--events` early and still print the `final.*` facts.

`power` events (`{"ev": "power", "state": "on_battery", "battery": 77}`) come when the device reports a new plug
status or charge level. The `power`/`battery` facts at open are what SDL knew after a 500 ms settle. A device that
sends reports only when something changes may not have sent one yet, so read `final.*` or the `power` events
after some input.

HIDAPI access per platform:

- **Linux** needs read/write access to the device's `/dev/hidraw*` node. Without it SDL silently falls back to
  evdev, so check `driver=` first.
- **macOS** opens the device through IOKit. On macOS 27 this worked from a terminal with no permission prompt
  (gamepads aren't covered by Input Monitoring). With `--no-hidapi`, an SInput device isn't offered as a gamepad
  at all: GameController.framework claims it and never presents it. With that turned off too
  (`SDL_JOYSTICK_MFI=0`), IOKit shows it as a joystick with no gamepad mapping, which the probe doesn't open.
- **Windows** opens it through the Windows HID API; not yet tried with an SInput device.

## tools/sinput_try.py

Drives an [ESP32-BLE-Gamepad](https://github.com/lemmingDev/ESP32-BLE-Gamepad) board running the
[ESP32-BLE-Gamepad-HIL](https://github.com/LeeNX/ESP32-BLE-Gamepad-HIL) `hil_runner` firmware (`sinput` profile)
over its serial console while `sdl3probe` watches. It covers buttons, hat, sticks, triggers, IMU and touchpad. It also
reads back what the probe's rumble, LED and player-index calls delivered to the board. Pair the board with the host
first; on Linux `--connect MAC` reconnects it through `bluetoothctl`. The serial port is `/dev/ttyUSB0` or similar
on Linux, `/dev/cu.usbserial-*` on macOS, `COM3` or similar on Windows.

```sh
pip install pyserial
python3 tools/sinput_try.py /dev/ttyUSB0 ~/sdl3/sdl3-3.4.22/bin/sdl3probe [--no-hidapi] [--connect MAC]
```

## Results so far

2026-10-21 on a Raspberry Pi 3B+ (Debian 13.7, kernel 6.18, BlueZ 5.82), with an ESP32-C3 running `hil_runner`
`sinput` firmware (library at 80a0d7cb) over BLE. Full logs are in
[results/2026-10-21-esp32c3](results/2026-10-21-esp32c3).

| | HIDAPI (SDL's SInput driver) | evdev (`--no-hidapi`, linux-hid-sinput loaded) |
|---|---|---|
| Path | `/dev/hidraw0`, wireless | `/dev/input/event3` |
| Buttons | 26, incl. misc1–6, 4 paddles, touchpad click | 19, no misc or touchpad click |
| Sticks, triggers, hat | ✅ | ✅ |
| Touchpad | ✅ 1 pad, 2 fingers, x/y/pressure | — |
| Accel / gyro | ✅ 200 Hz, values match what was sent | — |
| Rumble | ✅ device got left=200 right=40 | ✅ |
| RGB LED | ✅ | — |
| Player LED | ✅ player index 2 → device LED 3 | — |
| Battery | ❌ `unknown` (corner case 2; fixed in library 0.9.1, after this run) | `unknown` |

2026-11-24 on an x86 tester (Ubuntu, kernel 7.0, BlueZ, linux-hid-sinput 0.4.4), same board, firmware at f97085e5,
comparing four paths at once with the HIL repo's `tester/sdl3_compare.py`: HIDAPI and evdev, each under hid-generic
and under linux-hid-sinput. HIDAPI is the same under either kernel driver (hidraw is there either way), and so is
evdev under linux-hid-sinput, apart from what the table above says it lacks. **evdev under hid-generic** is where SDL
goes wrong: SDL guesses a mapping, and in it the d-pad (hat) comes out as `y`, the `z` axis (right stick X) as
`lefttrigger` and `rx` (left trigger) as `rightx`, and the special buttons (`back`) never arrive. There's no rumble
either. Button latency (press over serial to SDL event, p50 of 40) came out between 8.4 and 10.6 ms on every path.
evdev reads about 1 ms faster only because SDL times evdev events with the kernel's timestamp.

2026-12-16 on an Apple-silicon Mac (macOS 27.2.1), with an ESP32 (esp32dev) running `hil_runner` `sinput` over
BLE, using `sdl3-3.4.22-macos-universal`. `driver=hidapi` (path `DevSrvsID:…`, wireless). `sinput_try.py` gave the
same as the Pi's HIDAPI column: 26 buttons, sticks, hat, triggers, 1 touchpad with 2 fingers, accel/gyro at 200 Hz
with matching values, rumble left=200 right=40, RGB 10/20/30, player index 2 → LED 3, and both corner cases below.
The x86_64 slice under Rosetta found the same device the same way. Press to event (serial command to SDL's
`mono_ns`, 10 presses) was 18–32 ms, p50 ≈ 25 ms, with one at 57 ms. That's slower than Linux, likely macOS's BLE
connection interval, though one short run doesn't show it. `--no-hidapi` finds no gamepad on macOS; see
[HIDAPI access per platform](#sdl3probe).

### Corner case 1: a released trigger reads half-pulled

SDL's SInput driver treats the trigger's int16 minimum (−32768) as released and maps the full range to 0..32767.
The library sends the trigger value as set, and both the library and `hil_runner` use 0 for "released". So after
`AXIS rx 32767` then `AXIS rx 0`, SDL reports `lefttrigger 16383`. Every SDL3 app sees about 50% trigger at rest
once the trigger has moved. At startup SDL's own zeroed state hides it (`state.lefttrigger=0`) until the first
change. The evdev path shows the same, and so does macOS.

### Corner case 2: the battery level didn't reach SDL unless plug status was set (fixed in library 0.9.1)

SDL only reports power when the SInput plug-status byte is known: 1 no battery, 2 charging, 3 charged, 4 on battery
(`HandleStatePacket` in SDL's `SDL_hidapi_sinput.c`). For 0 (unknown) it drops the level. Up to 0.9.0 the library
derived plug status only from its BLE Battery Power State bits (`setPowerStateAll` and friends), so `BATTERY 77` on
its own left it unknown and SDL showed `power=unknown battery=-1`, while the linux-hid-sinput kernel driver showed
capacity 77. A new power state also waited for the next button or axis change, and `charged` never appeared.

[ESP32-BLE-Gamepad 0.9.1](https://github.com/lemmingDev/ESP32-BLE-Gamepad/releases/tag/v0.9.1)
([#368](https://github.com/lemmingDev/ESP32-BLE-Gamepad/pull/368)) fixed all three. A battery level set on its own
now reads as on battery, present with neither charging nor discharging reads as charged, and a power-state change
sends a report straight away. An idle SInput gamepad also resends its report every 60 s (the heartbeat,
`setSInputHeartbeatMs()`). With 0.9.1, after `BATTERY 77` (2026-12-16, SDL 3.4.22 on macOS 27; on a Raspberry Pi 4
the raw reports carry the same plug status and level):

| `hil_runner` | SDL `power` | SDL `battery` |
|---|---|---|
| (nothing) or `POWERSTATE 0 0 0 0` | `on_battery` | 77 |
| `POWERSTATE 3 3 2 2` (present, discharging) | `on_battery` | 77 |
| `POWERSTATE 3 2 3 2` (present, charging) | `charging` | 77 |
| `POWERSTATE 3 2 2 2` (present, neither) | `charged` | 100 (SDL forces it) |
| `POWERSTATE 2 0 0 0` (battery not present) | `no_battery` | 0 (SDL forces it) |
| `POWERSTATE 3 3 3 2` (discharging and charging both set) | `charging` | 77 |
| `POWERSTATE 3 3 2 3` (critically low) | `on_battery` | 77: SInput has no field for it |

Each change reached SDL as a `power` event with no button pressed. SDL's evdev path still shows `unknown`.

One gap remains in 0.9.1: SDL only takes the battery from a report it reads after it opens the gamepad, so `power=`
at open stays `unknown` until the next input, or the heartbeat up to 60 s later. That's
[#375](https://github.com/lemmingDev/ESP32-BLE-Gamepad/pull/375), merged after 0.9.1 (unreleased as of 2026-12-16):
the gamepad sends its report about 300 ms and 1.5 s after SDL's FEATURES request, and with it SDL had the battery
within about 1 s of the open on both hosts.

## Layout

```text
build.sh                       Linux: container wrapper (podman/docker): ./build.sh [arm64|amd64]
scripts/build-in-container.sh  Linux: fetch + verify SDL, headless cmake, sdl3probe, glibc check, tarball
scripts/build-native.sh        macOS (universal + arm64 + x64) and Windows (x64|arm64, MSVC from Git Bash)
src/sdl3probe.c                the probe
src/CMakeLists.txt             the probe's build on macOS and Windows
tools/sinput_try.py            hil_runner + sdl3probe driver
results/                       logs from runs on real hardware
.github/workflows/build.yml    all seven archives on native runners, lint; tags v* publish a release
.pre-commit-config.yaml        the lint/format/spelling hooks, run locally and in CI (see CONTRIBUTING.md)
.github/dependabot.yml         weekly grouped updates for GitHub Actions and pre-commit hooks
```

## Changes and releases

`main` is protected by a repository ruleset:

- every change lands through a pull request whose `ci` check has passed: all seven builds, the Intel Mac run, and
  lint (format, lint and spelling; see [CONTRIBUTING.md](CONTRIBUTING.md) to run it locally first);
- the branch must be up to date with `main` before merging, and review threads must be resolved;
- squash or rebase merges only, so history stays linear;
- no force pushes, and `main` can't be deleted.

Nobody bypasses this, the admin included.

Releases are cut from `main` only:

1. Merge the PRs that should go out, and check that `main`'s CI run is green.
2. Tag the merge commit with an annotated tag and push it. Use semver: minor for new platforms, probe output or an
   SDL bump; patch for fixes.

   ```sh
   git switch main && git pull --ff-only
   git tag -a v0.3.0 -m "v0.3.0: macOS and Windows builds"
   git push origin v0.3.0
   ```

3. CI builds everything again from the tag, checks that the tag points at a commit on `main` (it stops otherwise),
   writes `SHA256SUMS`, and publishes the GitHub release with generated notes.

Dependabot opens a grouped PR each Monday for newer GitHub Actions and pre-commit hooks, once a release is a week
old (`.github/dependabot.yml`). It goes through the same `ci` check as any other PR. The SDL release and the
`debian:trixie` image are bumped by hand.

`v*` tags are protected by a second ruleset: once pushed, they can't be moved or deleted. If a release turns out
bad, fix it on `main` and release the next patch version; don't re-tag.

## License

The probe, scripts and build files here are [MIT](LICENSE). The release archives also contain SDL3, which is under
the [zlib license](https://github.com/libsdl-org/SDL/blob/main/LICENSE.txt) (its text is in each archive under
`share/licenses/SDL3/`).
