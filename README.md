# Chameleon Icons

[![CI](https://github.com/farookeei/chameleon_icons/actions/workflows/ci.yaml/badge.svg)](https://github.com/farookeei/chameleon_icons/actions/workflows/ci.yaml)
[![Pub Version](https://img.shields.io/pub/v/chameleon_icons?color=blue)](https://pub.dev/packages/chameleon_icons)
[![Pub Points](https://img.shields.io/pub/points/chameleon_icons)](https://pub.dev/packages/chameleon_icons)
[![License: MIT](https://img.shields.io/badge/license-MIT-purple.svg)](https://opensource.org/licenses/MIT)

A cross-platform Flutter plugin and automated CLI tool to dynamically change app launcher icons at runtime on Android and iOS with zero manual native boilerplate.

---

## Overview

Dynamically changing app icons has traditionally been complex and error-prone:
* **Android:** Requires manual `<activity-alias>` declarations in `AndroidManifest.xml`, multi-density `mipmap` generation (`mdpi` to `xxxhdpi`), and complex `PackageManager` component-state manipulation.
* **iOS:** Requires manual configuration of nested `CFBundleAlternateIcons` dictionaries in `Info.plist`, retina `@2x` / `@3x` asset linking, and `UIApplication.setAlternateIconName` handling.

**Chameleon Icons solves both sides:**
1. **Unified Dart API:** A clean, idiomatic Flutter API (`changeIcon`, `resetIcon`, `getCurrentIcon`, `isAlternateIconsSupported`) that feels natural to Flutter developers.
2. **Automated CLI Engine:** Define icons once in `pubspec.yaml`, run `dart run chameleon_icons:generate`, and let the CLI resize all densities and inject all Android XML and iOS Plist configurations automatically.

---

## Platform Support

| Platform | Supported | Switching Engine |
| :--- | :--- | :--- |
| **Android** | **Yes** (API 24+) | `PackageManager.setComponentEnabledSetting` via `<activity-alias>` |
| **iOS** | **Yes** (iOS 15.0+) | `UIApplication.shared.setAlternateIconName(_:)` via `CFBundleAlternateIcons` |

---

## Installation

Add `chameleon_icons` to your `pubspec.yaml`:

```yaml
dependencies:
  chameleon_icons: ^0.3.0
```

Then run:
```bash
flutter pub get
```

---

## Quick Start (Automated with CLI)

### 1. Configure icons in `pubspec.yaml`

Add the `chameleon_icons` section to your `pubspec.yaml`:

```yaml
chameleon_icons:
  default_icon:
    image_path: "assets/icons/default.png"
  alternate_icons:
    dark:   # key used for file names and the generated Dart constant
      image_path: "assets/icons/dark.png"
    gold:
      image_path: "assets/icons/gold.png"
```

Each icon can set an optional `name` (the Android alias / iOS icon name). It defaults to `MainActivityDefault` for the default icon and `MainActivity<Key>` for alternates (`MainActivityDark`, `MainActivityGold`).

#### Adaptive icons (Android 8.0+)

Add a foreground image and a background (a `#RRGGBB` color or an image) to any icon to generate an [adaptive icon](https://developer.android.com/develop/ui/views/launch/icon_design_adaptive). Without them, Android uses the plain PNGs.

```yaml
chameleon_icons:
  default_icon:
    image_path: "assets/icons/default.png"
    adaptive_icon_foreground: "assets/icons/default_foreground.png"
    adaptive_icon_background: "#FFFFFF"
  alternate_icons:
    dark:
      image_path: "assets/icons/dark.png"
      adaptive_icon_foreground: "assets/icons/dark_foreground.png"
      adaptive_icon_background: "assets/icons/dark_background.png"
      adaptive_icon_foreground_inset: 16 # percent, 0-40 (default 16)
```

#### iOS background color

The App Store rejects app icons with transparency, so transparent areas of every iOS icon are filled with `background_color_ios` (default `#FFFFFF`) and the alpha channel is removed:

```yaml
chameleon_icons:
  background_color_ios: "#0B1210"
```

> **Coming from flutter_launcher_icons?** The option names match. chameleon_icons also generates your main app icon on Android and iOS, so the two tools would overwrite each other's files: use one of them for Android and iOS icons.

### 2. Run the Generator

Run the generator from your project root:

```bash
dart run chameleon_icons:generate
```

You can also specify a custom config file path:
```bash
dart run chameleon_icons:generate --path path/to/pubspec.yaml
```

**What the CLI does automatically:**
- **Android:**
  - Decodes and resizes your source images into all standard densities: `mipmap-mdpi`, `hdpi`, `xhdpi`, `xxhdpi`, and `xxxhdpi`.
  - For icons with adaptive settings, writes the foreground/background layers (`drawable-*/chameleon_*`), `mipmap-anydpi-v26/<icon>.xml` and `values/chameleon_icons_colors.xml`.
  - Removes the direct launcher intent filter from `.MainActivity` in `AndroidManifest.xml`.
  - Injects default icon metadata and `<activity-alias>` tags wrapped in idempotent anchor comments.
- **iOS:**
  - Generates full retina loose assets for Runner (`@2x`, `@3x`, `~ipad@2x`, `~ipad-pro@2x`) and the primary 1024×1024 AppIcon, with transparency removed.
  - Injects `CFBundleIcons` and `CFBundleIcons~ipad` into `ios/Runner/Info.plist` safely and idempotently.

---

<details>
<summary><b>Manual Native Setup (Optional)</b></summary>

If you prefer to configure your native files manually instead of using the CLI generator:

Open `android/app/src/main/AndroidManifest.xml` and make the following adjustments:

#### Step A: Remove the launcher intent filter from `<activity android:name=".MainActivity">`
Comment out or remove the `<intent-filter>` from your main activity so it is not launched directly without an alias:

```xml
<activity
    android:name=".MainActivity"
    android:exported="true"
    android:launchMode="singleTop"
    android:theme="@style/LaunchTheme"
    android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
    android:hardwareAccelerated="true"
    android:windowSoftInputMode="adjustResize">
    
    <meta-data
        android:name="io.flutter.embedding.android.NormalTheme"
        android:resource="@style/NormalTheme" />
    
    <!-- REMOVE or COMMENT OUT the launcher intent-filter from MainActivity:
    <intent-filter>
        <action android:name="android.intent.action.MAIN"/>
        <category android:name="android.intent.category.LAUNCHER"/>
    </intent-filter>
    -->
</activity>
```

#### Step B: Declare the default icon metadata
Inside the `<application>` tag, declare the name of your primary default alias:

```xml
<application ...>

    <!-- Required: Tells ChameleonIcons which alias represents the default icon -->
    <meta-data
        android:name="com.farookjamal.chameleon_icons.DEFAULT_ICON_ALIAS"
        android:value="MainActivityDefault" />

    <!-- ... activities ... -->
```

#### Step C: Add `<activity-alias>` for Default and Alternate Icons
Directly below `<activity android:name=".MainActivity">`, define an `<activity-alias>` for each icon:

```xml
    <!-- Primary Default Icon (Must have android:enabled="true") -->
    <activity-alias
        android:name=".MainActivityDefault"
        android:enabled="true"
        android:exported="true"
        android:icon="@mipmap/ic_launcher"
        android:targetActivity=".MainActivity">
        <intent-filter>
            <action android:name="android.intent.action.MAIN" />
            <category android:name="android.intent.category.LAUNCHER" />
        </intent-filter>
    </activity-alias>

    <!-- Alternate Icon 1: Dark (Must have android:enabled="false") -->
    <activity-alias
        android:name=".MainActivityDark"
        android:enabled="false"
        android:exported="true"
        android:icon="@mipmap/ic_launcher_dark"
        android:roundIcon="@mipmap/ic_launcher_dark_round"
        android:targetActivity=".MainActivity">
        <intent-filter>
            <action android:name="android.intent.action.MAIN" />
            <category android:name="android.intent.category.LAUNCHER" />
        </intent-filter>
    </activity-alias>

    <!-- Alternate Icon 2: Gold (Must have android:enabled="false") -->
    <activity-alias
        android:name=".MainActivityGold"
        android:enabled="false"
        android:exported="true"
        android:icon="@mipmap/ic_launcher_gold"
        android:roundIcon="@mipmap/ic_launcher_gold_round"
        android:targetActivity=".MainActivity">
        <intent-filter>
            <action android:name="android.intent.action.MAIN" />
            <category android:name="android.intent.category.LAUNCHER" />
        </intent-filter>
    </activity-alias>

</application>
```

---

### 2. iOS Configuration

#### Step A: Add PNG Assets to your iOS App Bundle
Add your alternate icon PNG files inside `ios/Runner/` at `@2x` (120×120 px) and `@3x` (180×180 px) resolutions:
* `ios/Runner/dark_icon@2x.png`
* `ios/Runner/dark_icon@3x.png`
* `ios/Runner/gold_icon@2x.png`
* `ios/Runner/gold_icon@3x.png`

> **Important:** In Xcode, ensure these image files are checked under **Target Membership -> Runner**.

#### Step B: Configure `Info.plist`
Open `ios/Runner/Info.plist` and add the `CFBundleIcons` dictionary under the root `<dict>` tag:

```xml
<key>CFBundleIcons</key>
<dict>
    <!-- Alternate Icons Configuration -->
    <key>CFBundleAlternateIcons</key>
    <dict>
        <key>MainActivityDark</key>
        <dict>
            <key>CFBundleIconFiles</key>
            <array>
                <string>dark_icon</string>
            </array>
            <key>UIPrerenderedIcon</key>
            <false/>
        </dict>
        <key>MainActivityGold</key>
        <dict>
            <key>CFBundleIconFiles</key>
            <array>
                <string>gold_icon</string>
            </array>
            <key>UIPrerenderedIcon</key>
            <false/>
        </dict>
    </dict>
    <!-- Primary Default Icon Configuration -->
    <key>CFBundlePrimaryIcon</key>
    <dict>
        <key>CFBundleIconFiles</key>
        <array>
            <string>AppIcon</string>
        </array>
    </dict>
</dict>
```

</details>

---

## Dart API Usage

### Type-Safe Declarative Switching (Recommended with Generator)

When you run `dart run chameleon_icons:generate`, it creates `lib/chameleon_icons.g.dart` with strongly-typed `ChameleonIconDefinition`s:

```dart
import 'package:flutter/material.dart';
import 'package:chameleon_icons/chameleon_icons.dart';
import 'chameleon_icons.g.dart'; // Auto-generated by CLI

final chameleon = ChameleonIcons();

// 1. Reactive active icon updates with ValueNotifier:
ValueListenableBuilder<ChameleonIconDefinition?>(
  valueListenable: chameleon.activeIconNotifier,
  builder: (context, activeIcon, _) {
    return ListView.builder(
      itemCount: ChameleonGeneratedIcons.all.length,
      itemBuilder: (context, index) {
        final iconDef = ChameleonGeneratedIcons.all[index];
        final isSelected = iconDef.key == activeIcon?.key;

        return ListTile(
          leading: Image.asset(iconDef.assetPath, width: 48, height: 48),
          title: Text(iconDef.label),
          trailing: isSelected ? const Icon(Icons.check, color: Colors.green) : null,
          onTap: () async {
            // 2. Set icon using the icon definition directly:
            await chameleon.setIcon(iconDef);
          },
        );
      },
    );
  },
);
```

### Direct / Programmatic Usage

You can also use string names directly:

```dart
final chameleon = ChameleonIcons();

// Check device support:
final isSupported = await chameleon.isAlternateIconsSupported();

if (isSupported) {
  // Switch to an alternate icon:
  await chameleon.changeIcon("MainActivityDark");

  // Query current active icon name:
  final current = await chameleon.getCurrentIcon();
  print("Active icon: $current");

  // Reset back to primary default icon:
  await chameleon.resetIcon();
}
```

---

## Platform Comparison

| Feature | Android Implementation | iOS Implementation |
| :--- | :--- | :--- |
| **Switching Mechanism** | `<activity-alias>` with `PackageManager.setComponentEnabledSetting` | `UIApplication.shared.setAlternateIconName(_:)` |
| **Default Icon Reset** | Re-enables default launcher alias and disables others | Passes `nil` to `setAlternateIconName(nil)` |
| **Current Icon Detection** | Resolves active launcher intent from `PackageManager` | Inspects `alternateIconName` or `CFBundlePrimaryIcon` |
| **Asset Location** | `android/app/src/main/res/mipmap-*` | `ios/Runner/` bundle resources |
| **Min Supported OS** | Android SDK 24+ (Android 7.0+) | iOS 15.0+ |

---

## Roadmap

* **Phase 1 (v0.0.1):** Core native runtime engine for Android & iOS with decoupled `changeIcon()` and `resetIcon()`. (Completed)
* **Phase 2 (v0.1.0):** Automated CLI image generation (`dart run chameleon_icons:generate`) for automatic multi-density asset resizing. (Completed)
* **Phase 3 (v0.1.0):** Automated injection into `AndroidManifest.xml` and `Info.plist`. (Completed)
* **Phase 4 (v0.2.0):** Type-safe generated icons and reactive `activeIconNotifier`. (Completed)
* **Phase 5 (v0.3.0):** Android adaptive icons and App Store-safe (non-transparent) iOS icons. (Completed)
* **Next:** Ready-to-use customizable UI components (Telegram-style `ChameleonIconGrid`).

---

## License

MIT License. Copyright (c) 2026 Farook Jamal.
