# Sihha (صحة) for iPhone and Android

**Your lab results, medications and watch data in one private place, ready for your next doctor visit.**

No AI model, no account, no cloud: everything stays on your phone. The app speaks English or Arabic, following the phone's language.

## What it does

- **Results:** add each value from a lab report with its unit and your lab's own range. The app flags what is low or high, shows how it changed since last time, and draws its history against the range.
- **Data:** steps, sleep, heart rate, resting heart rate, exercise, blood oxygen, breathing rate and wrist temperature from Apple Health (Apple Watch and iPhone), day by day for the last 30 days. Any of them can also come from a JSON or CSV file.
- **Meds:** medications and supplements, with dose and schedule, and whether you take them now.
- **Doctor visit:** a summary built by plain rules from your own records (out of range, changed 10% or more, taking now, medical profile), ready to share.
- **Coming up:** re-tests and follow-ups with their dates.
- **Medical profile:** blood type, conditions, allergies, doctors and notes.
- **Export and import** of all results and medications as one JSON file.

Sihha does not diagnose or recommend treatment. Medical decisions stay with your doctor.

## Install

**iPhone:**

1. Download `Sihha-unsigned.ipa` from this repository's latest release.
2. Install it with [Sideloadly](https://sideloadly.io) and an Apple ID. It needs iOS 17 or later.
3. Reading Apple Health needs the HealthKit entitlement in the signature. Without it, the Data tab says access was not granted and still accepts a file.

**Android:** download `Sihha.apk` from the same release and open it on the phone (allow installing from your browser or file manager once). Watch data comes from the HUAWEI Health app on HUAWEI phones.

## Build it yourself

[XcodeGen](https://github.com/yonaskolb/XcodeGen) with `ios/project.yml`; the app uses no third-party package. GitHub Actions builds the unsigned IPA in [`.github/workflows/build.yml`](.github/workflows/build.yml).

The Android app is in [`android/`](android) (Kotlin and Jetpack Compose, Gradle). GitHub Actions builds and tests it in [`.github/workflows/android.yml`](.github/workflows/android.yml).

## License

MIT. See [LICENSE](LICENSE).

Copyright (c) 2026 IbnKabed

## خريطة الملفات

- `android/` — أساسي: تطبيق Android بـ Kotlin وCompose؛ و`android/store/` مواد المتجر محلية خارج Git، و`android/build` و`android/app/build` مولَّد.
- `ios/` — أساسي: كود تطبيق iPhone بـ SwiftUI ومشروع XcodeGen.
- `.github/` — أساسي: بناء IPA على GitHub Actions.
- `backups/` — بيانات: النسخة الاحتياطية الواحدة يجددها أداة النسخ الاحتياطي، خارج Git.
- `exports/` — مولَّد: مخرجات تصدير محلية، خارج Git ويجوز حذفها.
