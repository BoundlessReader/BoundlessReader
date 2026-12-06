<div align="center">

<img src=".github/assets/banner.png" width="100%" alt="Boundless Reader: manga, manhwa, comics and light novels">

**The best manga, manhwa, comics and light novel reader.**

On iPhone, iPad, Android, Mac and Windows.

<p>
  <a href="https://apps.apple.com/app/id6804857456"><img src=".github/assets/buttons/app-store.svg" height="56" alt="Download on the App Store"></a>
  &nbsp;
  <a href="#google-play-beta"><img src=".github/assets/buttons/google-play-beta.svg" height="56" alt="Join the Google Play beta"></a>
</p>

<p>
  <a href="https://github.com/BoundlessReader/BoundlessReader/releases/latest"><img src=".github/assets/buttons/mac-dmg.svg" height="46" alt="Download the Mac app (DMG)"></a>
  &nbsp;
  <a href="https://github.com/BoundlessReader/BoundlessReader/releases/latest"><img src=".github/assets/buttons/windows-exe.svg" height="46" alt="Download the Windows app (installer)"></a>
  &nbsp;
  <a href="https://github.com/BoundlessReader/BoundlessReader/releases/latest"><img src=".github/assets/buttons/android-apk.svg" height="46" alt="Download the Android app (APK)"></a>
</p>

[![Latest release](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2FBoundlessReader%2FBoundlessReader%2Fbadges%2Frelease.json&style=flat-square&labelColor=141415&color=D9B25A)](https://github.com/BoundlessReader/BoundlessReader/releases/latest)
[![Downloads](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2FBoundlessReader%2FBoundlessReader%2Fbadges%2Fdownloads.json&style=flat-square&labelColor=141415&color=D9B25A)](https://github.com/BoundlessReader/BoundlessReader/releases)
[![Discord](https://img.shields.io/badge/Discord-join-D9B25A?style=flat-square&logo=discord&logoColor=ECE7DB&labelColor=141415)](https://discord.gg/BDbk4AYV72)
[![Website](https://img.shields.io/badge/boundless.moe-visit-D9B25A?style=flat-square&labelColor=141415)](https://boundless.moe)

[Download](#download) · [What's in it](#whats-in-it) · [Docs](https://boundless.moe/docs) · [Report a bug](https://github.com/BoundlessReader/BoundlessReader/issues/new?template=bug_report.yml) · [Request a feature](https://github.com/BoundlessReader/BoundlessReader/issues/new?template=feature_request.yml)

</div>

<br>

<table align="center" width="100%">
  <tr>
    <td align="center" width="25%"><img src=".github/assets/screens/01-library.jpg" width="100%" alt="Library: everything you read in one place"><br><sub><b>Library</b><br>Everything you read</sub></td>
    <td align="center" width="25%"><img src=".github/assets/screens/02-browse.jpg" width="100%" alt="Browse the sources you choose"><br><sub><b>Browse</b><br>The sources you choose</sub></td>
    <td align="center" width="25%"><img src=".github/assets/screens/03-novels.jpg" width="100%" alt="Novels, set just how you like them"><br><sub><b>Reader</b><br>Comics and novels, your way</sub></td>
    <td align="center" width="25%"><img src=".github/assets/screens/04-appearance.jpg" width="100%" alt="Accents, themes and app icons"><br><sub><b>Appearance</b><br>Accents, themes and icons</sub></td>
  </tr>
</table>

<a name="download"></a>
<p><img src=".github/assets/readme/heading-download.svg" height="40" alt="Download"></p>

| Platform | Get it |
| --- | --- |
| **iPhone and iPad** | [App Store](https://apps.apple.com/app/id6804857456), for iOS and iPadOS 17 or later |
| **Mac** | The DMG from [the latest release](https://github.com/BoundlessReader/BoundlessReader/releases/latest), or the [App Store](https://apps.apple.com/app/id6804857456) on an Apple silicon Mac |
| **Windows** | The installer (`setup.exe`) or the `msi` from [the latest release](https://github.com/BoundlessReader/BoundlessReader/releases/latest), for 64 bit Windows |
| **Android** | The [Google Play beta](#google-play-beta), or the APK from [the latest release](https://github.com/BoundlessReader/BoundlessReader/releases/latest). `arm64` suits most phones, `universal` works on any |

Updating from an earlier version keeps your library, progress and settings.

### Mac, from Terminal

```bash
bash <(curl -fsSL "https://raw.githubusercontent.com/BoundlessReader/BoundlessReader/main/install.sh")
```

This installs or updates Reader in /Applications and checks the download against the checksum GitHub publishes for it. Add `--demo` to preview the installer without installing anything. The script is [install.sh](install.sh), so you can read it first.

### Windows, from PowerShell

```powershell
irm https://raw.githubusercontent.com/BoundlessReader/BoundlessReader/main/install.ps1 | iex
```

This installs or updates Reader for your account and checks the installer against the published checksum. The script is [install.ps1](install.ps1).

### Google Play beta

Reader on Google Play is a closed test for now. Google needs at least 12 testers for 14 days before an app can go public on the Play Store, so joining helps get it there. With the Google account that is on your phone:

1. Join [the testers group](https://groups.google.com/g/boundless-testers).
2. Open [the testing page](https://play.google.com/apps/testing/moe.boundless) and tap **Become a tester**. That link starts working once Google approves the test build.
3. Install Reader from [Google Play](https://play.google.com/store/apps/details?id=moe.boundless) and keep it installed for at least 14 days.

Prefer not to wait? The APK in [the latest release](https://github.com/BoundlessReader/BoundlessReader/releases/latest) installs right away. On Android, stick to one channel: an APK from here can't update a Google Play install, or the other way round.

<a name="whats-in-it"></a>
<p><img src=".github/assets/readme/heading-whats-in-it.svg" height="40" alt="What's in it"></p>

<table width="100%">
  <tr>
    <td width="50%"><img src=".github/assets/readme/feature-read-your-way.svg" width="100%" alt="Read your way"></td>
    <td width="50%"><img src=".github/assets/readme/feature-comics.svg" width="100%" alt="Comics"></td>
  </tr>
  <tr>
    <td width="50%"><img src=".github/assets/readme/feature-novels.svg" width="100%" alt="Novels"></td>
    <td width="50%"><img src=".github/assets/readme/feature-offline.svg" width="100%" alt="Offline"></td>
  </tr>
  <tr>
    <td width="50%"><img src=".github/assets/readme/feature-tracking.svg" width="100%" alt="Tracking"></td>
    <td width="50%"><img src=".github/assets/readme/feature-everywhere.svg" width="100%" alt="Everywhere"></td>
  </tr>
  <tr>
    <td width="50%"><img src=".github/assets/readme/feature-cloudflare.svg" width="100%" alt="Cloudflare"></td>
    <td width="50%"><img src=".github/assets/readme/feature-privacy.svg" width="100%" alt="Privacy"></td>
  </tr>
</table>

<a name="help"></a>
<p><img src=".github/assets/readme/heading-help.svg" height="40" alt="Help and feedback"></p>

- **Something broken?** [Open a bug report](https://github.com/BoundlessReader/BoundlessReader/issues/new?template=bug_report.yml). The Error Log on the More page helps a lot.
- **Have an idea?** [Suggest a feature](https://github.com/BoundlessReader/BoundlessReader/issues/new?template=feature_request.yml).
- **Missing a site?** [Request a source](https://github.com/BoundlessReader/BoundlessReader/issues/new?template=source_request.yml).
- **Questions and chat:** [Discussions](https://github.com/BoundlessReader/BoundlessReader/discussions) or [Discord](https://discord.gg/BDbk4AYV72).
- **Anything private:** support@boundless.moe.

Please search existing issues first, and add a thumbs up to the one that matches yours rather than opening a new one.

<a name="about"></a>
<p><img src=".github/assets/readme/heading-about.svg" height="40" alt="About this repository"></p>

This repository hosts release builds, release notes and issue tracking. The source code is not public. Release builds are obfuscated.

Found a security or privacy issue? Please report it privately, as [SECURITY.md](SECURITY.md) explains.

<div align="center">
<sub><a href="https://boundless.moe/privacy">Privacy</a> · <a href="https://boundless.moe/terms">Terms</a> · © Boundless. All rights reserved.</sub>
</div>
