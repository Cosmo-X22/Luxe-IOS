# Luxe-IOS

**Luxe-IOS** is a streamlined, high-performance Minecraft: Java Edition launcher designed specifically for iOS devices. Built with a focus on speed, stability, and usability, Luxe-IOS aims to push the boundaries of what is possible with mobile Java gaming—offering a smoother, more responsive Minecraft experience directly on your iPhone or iPad.

## ✨ Key Features

* **Performance-First Design:** Tuned specifically to squeeze better frame rates and smoother frame times out of Apple silicon compared to other major iOS Java launchers.
* **Clean, Modern Interface:** Designed to be intuitive and easy to navigate on touchscreens.
* **Custom Rendering Integration:** Powered by **MobileGlues**, enabling modern OpenGL rendering capabilities tailored for mobile GPUs.
* **Active Development:** Continuously refined to improve compatibility, stability, and overall user experience on iOS.

## 📋 Prerequisites

Before installing **Luxe-IOS**, make sure you have the following ready (no computer required on supported iOS versions):

* **a-Shell mini** (or full **a-Shell**) — Free on the App Store
* **WireGuard** — Free on the App Store (used for the local Loopback tunnel)
* **Wi-Fi Connection** (Required for local loopback networking)
* **Developer Mode** enabled on your iOS device (`Settings` > `Privacy & Security` > `Developer Mode`)
* **Your Apple Account** (a free account works; apps last 7 days and can be refreshed)
* **StikDebug** — Used to launch Luxe-IOS with JIT enabled

> **Links to Original Projects:**
>
> * **siboot:** [FrizzleM/siboot on GitHub](https://github.com/FrizzleM/siboot)

## 🚀 Detailed Installation Guide

You can install **Luxe-IOS** directly on your iOS device using **siboot**, **a-Shell mini**, and **WireGuard** for the loopback connection.

### Step 1: Set Up WireGuard Loopback

1. Install **WireGuard** from the App Store.
2. Download the `Loopback.conf` file (available from `sideinstaller.net/loopback` or generated directly inside **siboot** later when it prompts you to save `Loopback.conf` to Files).
3. Open **WireGuard**, tap **`+`** > **Create from file or archive**, and select `Loopback.conf`.
4. Ensure you are connected to **Wi-Fi**, then toggle the **Loopback** tunnel **ON** inside WireGuard.

### Step 2: Install & Run siboot in a-Shell mini

1. Open **a-Shell mini** (or full **a-Shell**) on your iOS device.
2. Paste the following command and press **Return**:

```sh
curl -fsSL https://raw.githubusercontent.com/FrizzleM/siboot/main/ashell/install.sh | sh
```

3. Tap **Allow** if iOS asks for local network permission.
4. This downloads, verifies, and launches **siboot**'s local interface directly inside **a-Shell mini**. *(Keep a-Shell mini open while siboot runs, as iOS pauses it in the background.)*

> **Tip:** Once installed, you can launch siboot again anytime by simply typing `siboot` in **a-Shell mini**, or update it by running `siboot update`.

### Step 3: Pair, Sign In & Install Luxe-IOS

1. **Pair your device (First time only):**
   * In siboot, tap **Start pairing**. A Picture-in-Picture window will appear to keep siboot running and display a 6-digit pairing code.
   * Open **Settings** > **Privacy & Security** > **Developer Mode**, scroll to the bottom, tap **Pair with siboot**, and enter your device passcode followed by the 6-digit code.
   * Return to **a-Shell mini** once Settings confirms pairing is complete.
2. **Download Luxe-IOS:**
   * Download the latest `Luxe-IOS.ipa` from the [Releases](https://github.com/Cosmo-X22/Luxe-IOS/releases) page.
3. **Sign In & Sideload:**
   * Select the downloaded `Luxe-IOS.ipa` in **siboot** (make sure the **Loopback** tunnel in WireGuard is **ON**).
   * Sign in with your Apple Account email, password, and 2FA verification code. *(siboot runs fully locally—your password is sent only to Apple and is never saved.)*
   * Wait for siboot to sign and install **Luxe-IOS**.
4. **Trust Your Developer Certificate (First time only):**
   * Go to **Settings** > **General** > **VPN & Device Management**.
   * Select your Apple Account profile and tap **Trust**.

### Step 4: Launch with JIT via StikDebug

Because Minecraft: Java Edition runs on the JVM (Java Virtual Machine), iOS requires **Just-In-Time (JIT)** compilation to execute game code at playable speeds.

1. Make sure **Loopback** in WireGuard is connected (when required by your setup).
2. Open **StikDebug** on your iOS device.
3. Locate **Luxe-IOS** in your list of installed applications.
4. Select **Luxe-IOS** and choose **Launch with JIT** (or attach JIT).
5. Once StikDebug successfully enables JIT and opens the app, log in with your Microsoft account and you are ready to play!

> **Note:** Free Apple Accounts require apps to be refreshed every **7 days** (you can refresh them from the **My apps** tab in siboot). Paid developer accounts last 1 year.

## 🔑 CurseForge API Key

A **CurseForge API key is not included** with Luxe-IOS by default. If you want to browse or download mods/modpacks directly through CurseForge inside the launcher, you can add your own key in the settings.

An optional key you can use is:

```text
$2a$10$bL4bIL5pUWqfcO7KQtnMReakwtfHbNKh6v1uTpKlzhwoueEJQnPnm
```

## ⚠️ Disclaimers & Compatibility

### Performance

* **Overall Performance:** While hardware varies across iPhone and iPad models, **Luxe-IOS offers an overall performance improvement compared to the other major iOS Java launchers.**
* **Device Variability:** Actual frame rates and loading times may vary depending on your specific iOS device, available RAM, iOS version, thermal throttling, and in-game video settings (render distance, shaders, entity distance, etc.).

### Mods & Modpacks

* **Modpacks:** Full modpacks may **not** work reliably (or at all) due to strict iOS memory limits and mobile architecture constraints. Lightweight mod setups and individual performance mods are recommended over massive packs. Updates in near Futur may or may not resolve some of these issues.
* **Individual Mods:** Certain mods rely on desktop-only libraries or features that are incompatible with the mobile environment.
  * **Crash Assistant:** This mod simply **does not work** on iOS. While it will not cause issues with your launcher or game, it is non-functional in this environment.

## 🙏 Acknowledgments & Credits

Luxe-IOS would not exist without the incredible work of the open-source mobile Minecraft and iOS sideloading communities. A huge thank you to:

* **The original creators and contributors of Amethyst / PojavLauncher:** Thank you for pioneering Minecraft: Java Edition on mobile devices and laying the groundwork that made projects like Luxe-IOS possible.
* **The creator of MobileGlues:** Thank you for developing the MobileGlues renderer, which makes modern, high-performance OpenGL translation on mobile GPUs a reality.
* **FrizzleM & the [siboot](https://github.com/FrizzleM/siboot) project:** Thank you for creating an open-source, on-device sideloading tool that makes installing apps like Luxe-IOS possible without a computer.

## 🤝 Contributing & Support

Found a bug, have a feature request, or want to share feedback? Feel free to open an issue or submit a pull request on the [Luxe-IOS GitHub Repository](https://github.com/Cosmo-X22/Luxe-IOS).

*Disclaimer: Luxe-IOS is not affiliated with, endorsed by, or associated with Mojang AB or Microsoft. You must own a legitimate copy of Minecraft: Java Edition to play.*