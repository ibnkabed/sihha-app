# Sihha (صحة) for iPhone and Android

**Your lab results, medications and watch data in one private place, ready for your next doctor visit.**

[![Watch the Sihha demo](docs/demo.gif)](https://youtu.be/EXoTqlLED1A)

**[Watch the full video on YouTube](https://youtu.be/EXoTqlLED1A)**.

<p align="center">
  <a href="#install"><img src="https://img.shields.io/badge/iPhone-how%20to%20install-111111?style=for-the-badge&logo=apple&logoColor=white" alt="Install on iPhone"></a>
  &nbsp;
  <a href="https://appgallery.huawei.com/app/C120017933"><img src="https://img.shields.io/badge/Android-HUAWEI%20AppGallery-C7000B?style=for-the-badge&logo=huawei&logoColor=white" alt="Sihha on HUAWEI AppGallery"></a>
  &nbsp;
  <a href="https://github.com/ibnkabed/sihha-app/releases/latest/download/Sihha.apk"><img src="https://img.shields.io/badge/Android-download%20Sihha.apk-2e7d32?style=for-the-badge&logo=android&logoColor=white" alt="Download Sihha.apk for Android"></a>
</p>

**📲 On HUAWEI AppGallery:** [Sihha on AppGallery](https://appgallery.huawei.com/app/C120017933), or open the store and search for: Sihha. Install it straight from the store, no other download needed.

No AI model, no account, no cloud: everything stays on your phone. The app speaks English or Arabic, following the phone's language.

## What it does

- **Today:** your week as rings, for steps, sleep, heart rate and more, each against your goal or your own usual, then what is outside your lab's range and what is coming up.
- **Data:** each measure month by month, with a chart, the average, highest and lowest day, and a calendar that shows every day at a glance. It comes from Apple Health on iPhone and HUAWEI Health on HUAWEI phones, or from a JSON or CSV file.
- **Goals:** set your own for steps, sleep and exercise.
- **Results:** add each value from a lab report with its unit and your lab's own range. A bar shows where the value sits in the range, what is low or high is flagged, and a chart draws its history.
- **Meds:** medications and supplements, with dose and schedule, and whether you take them now.
- **Summary for your doctor:** built by plain rules from your own records (out of range, changed 10% or more, taking now, medical profile), ready to share.
- **Coming up:** re-tests and follow-ups with their dates.
- **Medical profile:** blood type, conditions, allergies, doctors and notes.
- **Light and dark,** following the phone.
- **Export and import** of all results and medications as one JSON file.

Sihha does not diagnose or recommend treatment. Medical decisions stay with your doctor.

## Install

**iPhone (from a Windows PC):**

1. Download [Downloadal.exe](https://github.com/ibnkabed/sihha-app/releases/latest/download/Downloadal.exe), the free tool for **installing iOS apps from Windows**. It needs Apple Devices (or iTunes) from the Microsoft Store. Windows SmartScreen may warn that it is unsigned: choose **More info**, then **Run anyway**.
2. Download [`Sihha-unsigned.ipa`](https://github.com/ibnkabed/sihha-app/releases/latest/download/Sihha-unsigned.ipa): Downloadal picks it up from your Downloads folder by itself. Connect the iPhone by cable and unlock it, type your Apple Account in Downloadal (a free one is enough) and press **Install** beside Sihha. Downloadal signs it with your account and installs it. It needs iOS 17 or later.
3. The first time, on the iPhone: turn on Developer Mode (Settings › Privacy & Security), then trust your account (Settings › General › VPN & Device Management).
4. Reading Apple Health needs the HealthKit entitlement in the signature. Without it, the Data tab says access was not granted and still accepts a file.

With a free Apple Account an installed app runs for 7 days. Downloadal renews it by itself every 5 days (a setting you can change) when the iPhone is on the same Wi-Fi (or the cable). Your password goes to Apple only, and is kept in Windows Credential Manager only if you tick "Remember". Downloadal's source code is in [ibnkabed/downloadal-desktop](https://github.com/ibnkabed/downloadal-desktop).

On a Mac, or to use another sideloading tool, `Sihha-unsigned.ipa` stays in the release.

**Android:** install it straight from [HUAWEI AppGallery](https://appgallery.huawei.com/app/C120017933) (or search the store for Sihha). Without AppGallery, download `Sihha.apk` from the same release and open it on the phone (allow installing from your browser or file manager once). Watch data comes from the HUAWEI Health app on HUAWEI phones.

## Build it yourself

[XcodeGen](https://github.com/yonaskolb/XcodeGen) with `ios/project.yml`; the app uses no third-party package. GitHub Actions builds the unsigned IPA in [`.github/workflows/build.yml`](.github/workflows/build.yml).

The Android app is in [`android/`](android) (Kotlin and Jetpack Compose, Gradle). GitHub Actions builds and tests it in [`.github/workflows/android.yml`](.github/workflows/android.yml).

## Privacy

Everything stays on your phone. See [PRIVACY.md](PRIVACY.md).

## Support

A problem or a question? Write on the [support page](https://ibnkabed-support.pages.dev/?app=sihha&lang=en), or choose Support in the app.

## License

MIT. See [LICENSE](LICENSE).

The [`downloadal/`](downloadal) folder is the source of `Downloadal.exe`, the free Windows tool on this repository's Releases, under its own license, GPL-3.0-or-later ([downloadal/LICENSE](downloadal/LICENSE)).

Copyright (c) 2026 IbnKabed
