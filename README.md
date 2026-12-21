# Luxe

A considered, elegant Minecraft: Java Edition experience for iPhone and iPad.
Luxe builds on the project’s iOS launcher foundation with refined rendering, touch controls,
and tools for running Java Edition on a mobile device. Performance depends on
your device, Minecraft version, renderer, settings, and mods; improvements over
other builds are a goal, not a guaranteed benchmark result.

> **Modpacks might not work.** Many are designed for desktop operating systems,
> require incompatible native code or separate processes, or exceed the memory
> available on iOS. Test a clean vanilla instance first, then add mods gradually.
> Crash Assistant, for example, attempts to start a separate desktop process that
> the iOS sandbox does not permit.

## Features

- Minecraft: Java Edition with Microsoft account sign-in and downloaded game files.
- Vanilla instances and supported Fabric, Forge, NeoForge, and Quilt loaders.
- MobileGlues, Zink and GL4ES renderers; on-screen controls, keyboard and gamepad.
- Mod and modpack browsing via Modrinth and CurseForge (requires your own API key).
- Bundled Java runtimes in full release builds and patched SDL3 for newer versions.

Minecraft files are downloaded separately; a Microsoft account with Minecraft:
Java Edition is required. This project is experimental, and compatibility varies.

## Install

1. Download the latest IPA from this repository's **Releases** page. Release IPAs
   are unsigned and must be signed and installed with an appropriate tool.
2. For StikDebug, use a development signature and a provisioning profile that
   permits debugger attachment (`get-task-allow`). A distribution certificate may
   prevent JIT from working. Signing tools can change the bundle identifier.
3. Install [StikDebug](https://github.com/StikDebug/StikDebug) and follow its
   instructions to pair your device and configure the required VPN/tunnel. Pairing
   requirements depend on the device and iOS version.

Luxe uses the bundle identifier `com.cosmo-x22.luxe` before signing. This differs
from the previous launcher ID, so it installs as a separate app and will not
automatically inherit existing data. Back up worlds and instances, then copy them
into Luxe after installation.

## StikDebug: import the JIT script and launch

Use these steps for the **StikDebug JIT path**. JIT is required for the Java runtime;
just opening the launcher normally is not a substitute for enabling it.

1. Open Luxe once after installation so it exports the bundled
   script, then quit it completely. You do not need to launch a game yet.
2. Open the **Files** app and locate `LuxeJIT.js` in **On My iPhone/iPad →
   Luxe**. The script comes with the IPA and is copied into the
   app's Documents folder at startup. If it is missing, reopen the app and check
   that file sharing is enabled by your installer.
3. Open StikDebug. Import the pairing file or complete its pairing flow, and
   connect the VPN/tunnel required by your StikDebug version.
4. In StikDebug's app list, find Luxe. Long-press it, choose
   **Assign Script** (wording may vary), and select the bundled
   `LuxeJIT.js` from Files. Assign it again after reinstalling if the
   association is lost.
5. **Launch or enable JIT for the app from StikDebug**, then return to the
   launcher. Keep StikDebug running and attached when the device requires
   debugger-assisted JIT. Check that the launcher reports JIT as enabled before
   starting an instance. Do this again after a full app restart or when switching
   instances requires a new process.

The launcher also attempts to request StikDebug automatically and sends the
bundled script where needed. If that handoff fails, follow the manual steps above.
On devices requiring debugger-assisted JIT, do not close StikDebug or start the
game without its debugger/script: the game may fail or crash. Other methods,
including TrollStore on supported devices, have different JIT requirements.

## CurseForge setup

CurseForge requires an API key issued by CurseForge. In **Settings → CurseForge
API**, enter your key and tap **Save API key**; it is stored in the iOS Keychain.
Reopen the content browser and select CurseForge. A rejected key or connection
error is shown instead of an empty list. Removing your saved key falls back to a
bundled key if the build includes one. Never share your key in screenshots or logs.
Some authors do not allow third-party downloads; those files cannot be installed
through the API even with a valid key.

## Hardware keyboard

Connect a Bluetooth or USB keyboard before or during a game. The game surface
receives key presses and releases automatically after the game finishes loading;
use Minecraft's own Controls screen to adjust bindings. Text input is forwarded
to the game as well. Opening the launcher menu or software keyboard temporarily
releases game keys; focus returns when you close it. Touch controls remain
available. A physical mouse is not currently implemented by this change.

The launcher has Home, Instances, Discover, and Settings tabs. Use **Create**
to choose a Minecraft version and loader, or Discover to browse content. Each
installed instance has its own Play and settings buttons. The bottom bar uses
native Liquid Glass on iOS 26, with a material fallback on older supported iOS
versions.

## First game launch

1. Sign in with your Microsoft account.
2. Select a Minecraft version and install it, initially without a mod loader.
3. Enable JIT as described above and press **Play**.
4. Once vanilla works, add a loader and mods one at a time. Lower render distance
   or resolution and avoid heavy shaders if your device runs out of memory.

## Troubleshooting

- **JIT required:** verify the signing profile allows debugging, StikDebug is
  paired, the tunnel is connected, and the app was launched with the assigned
  script. Inspect the launcher's JIT diagnostics.
- **Nothing starts and Minecraft has no log:** after a launch attempt, look in
  Files → Luxe → `launcher-diagnostics.txt`. It records the launcher
  stage, version, renderer, installed Java versions and JIT status, but no
  account token. It is overwritten on the next launch attempt.
- **A shader pack fails:** try MobileGlues with a compatible Iris or Oculus
  version and a lightweight shader pack. Compatibility varies by pack and
  device; enabling Iris does not guarantee that every shader works.
- **A modpack crashes:** first test vanilla. Remove desktop-only or incompatible
  mods, then check `logs/latest.log` and the instance's `crash-reports` folder.
- **Newer versions cannot load SDL3:** use a release containing
  `Frameworks/libSDL3.dylib`. Local builds must run `Scripts/fetch-sdl3.sh`
  before `xcodegen generate`.
- **Switching instances:** Java can start only once per process. Quit and reopen
  through StikDebug when prompted, then re-enable JIT for the new process.

SideInstaller's JIT feature is another manual path on supported devices, but it
does not execute Luxe's custom debugger script. Use StikDebug for the
script-dependent JIT path; compatibility is device- and iOS-version-dependent.

## Building

The repository's GitHub Actions workflow builds an unsigned iOS IPA, fetches and
checks required runtime components, and publishes a prerelease when successful.
For local builds, Xcode, XcodeGen, Java 8, Rust, CMake, Ninja, and the dependencies
in `Scripts/` are required. See the scripts for build steps and upstream patches.
The IPA is unsigned: an appropriate signing identity and profile are needed to
install it. JIT and gameplay must be tested on a physical device.

## License and attribution

Luxe is distributed under [AGPL-3.0](LICENSE). See [NOTICE](NOTICE)
for third-party licenses and attribution, and [upstream SDL3 fork](https://github.com/FlameLaunchers/FlameLauncher-SDL3)
for related native build scripts and patches.

Minecraft is a trademark of Mojang AB. This project is not affiliated with or
endorsed by Mojang AB or Microsoft.

### Appearance, language, and account

Open **Settings** to find General settings, App design, and Skin & account.
App design includes a custom accent color picker, alternate icons (where supported
by iOS), a photo-library background for the main tabs, and a Liquid Glass switch.
Photos are copied into the app's private storage and darkened for readability.
Native Liquid Glass requires iOS 26; older systems
use a translucent material. Change language in General settings and reopen the
app. German coverage is currently partial; untranslated text falls back to English.

For skins, sign in with the Microsoft account that owns Minecraft: Java Edition,
choose a 64×64 or 64×32 PNG, select Classic or Slim, and upload it to your Minecraft
profile. Profile changes may take time to appear; a network connection is required.

Custom Home Screen photos: iOS only permits an app to switch between its bundled
alternate icons. To use a personal image, create an **Open App** shortcut in
Apple Shortcuts, add it to the Home Screen, and choose a photo for its icon.
This creates a shortcut; it does not replace the app's actual icon.
