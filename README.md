# Kubai Icons for Flutter

[pub.dev](https://pub.dev/packages/kubai_icons_flutter) · [简体中文](README.zh-CN.md) · [Original icon browser](https://icons.kubai.design/)

Add a folder that opens on hover, a bell that rings on tap, or a static icon that follows your app theme. This unofficial Flutter port includes all **5,345 icons** in Kubai Icons 0.20.1. Kubai087 and the Kubai Icons contributors created the original artwork and motion. Chevey339 and contributors maintain the Flutter port independently.

![Six Flutter-rendered icons showing their layered, duotone and line motions](doc/motion.gif)

## Install

The package requires Flutter 3.32 or later and Dart 3.8 or later. Drawings and motion data ship with your app and work offline.

```sh
flutter pub add kubai_icons_flutter
```

## Use an icon

Paste this into a Flutter app to try a folder that opens on hover or tap.

```dart
import 'package:flutter/material.dart';
import 'package:kubai_icons_flutter/kubai_icons_flutter.dart';

void main() => runApp(
  const MaterialApp(
    home: Scaffold(
      body: Center(
        child: KubaiIcon.animated(
          KubaiIcons.folder,
          size: 48,
          color: Color(0xff5393ff),
          semanticLabel: 'Folder',
        ),
      ),
    ),
  ),
);
```

Use the default constructor for a still icon. In a button or tab, pass the parent state through `active` to control the motion.

```dart
Widget folderButton(bool isOpen, VoidCallback toggle) {
  return IconButton(
    tooltip: isOpen ? 'Close folder' : 'Open folder',
    onPressed: toggle,
    icon: KubaiIcon(KubaiIcons.folder, active: isOpen),
  );
}
```

| Style | Typed name | Entries |
| --- | --- | ---: |
| Layered | `KubaiIcons.folder` | 3,105 |
| Duotone | `KubaiDuotoneIcons.folder` | 802 |
| Line | `KubaiLineIcons.folder` | 1,438 |

Names use Dart lower camel case. For example, upstream `folder-plus` is `KubaiIcons.folderPlus`. Use named constants to let the release compiler discard unused drawings. A picker that needs every icon can import `package:kubai_icons_flutter/kubai_catalog.dart` and read `kubaiCatalog[KubaiStyle.layered]!`.

## Release build size

Named icons are tree-shaken individually. We built the same small app four ways with Flutter 3.47.6 and `kubai_icons_flutter` 0.1.1. We counted the icon drawings in the compiled Android arm64 and iOS arm64 release binaries. The baseline declared the package dependency and displayed two empty widgets.

| App content | Icons retained on each platform | Android arm64 APK | Increase over baseline |
| --- | ---: | ---: | ---: |
| No icons | 0 | 13.22 MiB | — |
| Static `KubaiIcons.folder` | 1 | 13.41 MiB | 192 KiB |
| Static folder and animated `KubaiLineIcons.bell` | 2 | 13.41 MiB | 192 KiB |
| Runtime lookup across the full `kubaiCatalog` | 5,345 | 26.10 MiB | 12.88 MiB |

The APK increase includes the shared renderer and packaging overhead. Each retained icon includes its own motion data, even with the static constructor. Static drawing leaves the motion compressed until the widget plays it or draws an explicit timeline position. For a control that switches among a few icons at runtime, put just those named constants in a list or map.

## Motion and appearance

| API | Behavior |
| --- | --- |
| `KubaiIcon(icon)` | Shows the resting pose. |
| `KubaiIcon.animated(icon)` | Handles hover and tap. Toggle icons keep their on/off state. |
| `active: isOpen` | The parent drives the motion. Layered and duotone icons can open and close. Line icons play once or loop according to their definition. |
| `progress: 0.5` | Holds the forward motion halfway through its timeline. Accepts values from 0 to 1 and takes precedence over `active`. |
| `size`, `color`, `badgeColor` | Size and accent color inherit from `IconTheme`. Set `badgeColor` to tint a corner badge independently. |
| `semanticLabel` | Gives a standalone icon an accessible name. For buttons, put the label on the parent control. |

Automatic motion respects the system's reduced-motion setting. The port includes the default drawing variant of each style. Sampled motion, canvas shadows, inner highlights, and platform text rendering can look slightly different from the browser.

## Try the gallery

The example lets you search names, switch styles, change the accent and replay an icon.

```sh
git clone https://github.com/Chevey339/kubai_icons_flutter.git
cd kubai_icons_flutter/example
flutter pub get
flutter run -d chrome
```

On macOS, `flutter run -d macos` opens the native gallery.

## How the port works

The generator runs the pinned upstream JavaScript definitions at build time and records paths, transforms, opacity and timing. Flutter draws the resulting vectors on its canvas. Each icon has separate compressed drawing and motion data. The widget loads the motion when it first needs to play it. The MyGo community port was a reference for this build-time sampling approach. [Kubai Icons for MyGo](https://github.com/yldm-tech/mygo-kubai-icons)

To reproduce the generated library, use Node 20.6+ in the repository root. The following check compares the committed Dart files to freshly generated output.

```sh
npm ci --prefix tool
node tool/generate.mjs --check
flutter pub get
flutter test
```

Run `node tool/generate.mjs` to write the generated files after an upstream update.

## Credits and license

The Flutter implementation and the upstream icon definitions are MIT licensed. Keep the copyright and permission notices when redistributing the code or a substantial portion of the icon data. The package includes the original upstream license verbatim. [Flutter package license](LICENSE) · [Original icon license](licenses/kubai-icons.txt) · [Attribution notice](NOTICE)

Kubai and Lumno names and logos remain with their respective rights holders. The upstream website and icon-authoring skill have separate licenses. [Upstream licensing details](https://github.com/kubai087/kubai-icons/blob/master/LICENSING.md)
