# Kubai Icons for Flutter

[pub.dev](https://pub.dev/packages/kubai_icons_flutter) · [English](README.md) · [原版图标浏览器](https://icons.kubai.design/zh/)

在 Flutter 里显示一个静态图标，或让文件夹在鼠标悬停时展开、铃铛在轻点时摇动。这个**非官方社区移植**收录了 Kubai Icons 0.20.1 的全部 **5,345 个图标**。原始图形和动效由 Kubai087 及 Kubai Icons 贡献者创作，Flutter 版本由 Chevey339 及贡献者独立维护。

![Flutter 实际绘制的六个图标，依次展示分层、双色和线性动效](doc/motion.gif)

## 安装

需要 Flutter 3.32 或更高版本，以及 Dart 3.8 或更高版本。图标与动效随应用打包，可以离线使用。

```sh
flutter pub add kubai_icons_flutter
```

## 使用

把以下示例放进 Flutter 应用，鼠标悬停或轻点文件夹即可播放动效。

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
          semanticLabel: '文件夹',
        ),
      ),
    ),
  ),
);
```

使用默认构造函数即可显示静态图标。在按钮或标签栏里，可以把选中状态传给 `active`，让图标跟随父组件展开和收起。

```dart
Widget folderButton(bool isOpen, VoidCallback toggle) {
  return IconButton(
    tooltip: isOpen ? '关闭文件夹' : '打开文件夹',
    onPressed: toggle,
    icon: KubaiIcon(KubaiIcons.folder, active: isOpen),
  );
}
```

| 风格 | Dart 常量示例 | 条目数 |
| --- | --- | ---: |
| 分层 | `KubaiIcons.folder` | 3,105 |
| 双色 | `KubaiDuotoneIcons.folder` | 802 |
| 线性 | `KubaiLineIcons.folder` | 1,438 |

图标名采用小驼峰写法，例如上游的 `folder-plus` 对应 `KubaiIcons.folderPlus`。应用按名称引用常量时，发布构建可以裁掉未使用的图标。制作图标选择器时，可以单独导入 `package:kubai_icons_flutter/kubai_catalog.dart`，通过 `kubaiCatalog[KubaiStyle.layered]!` 枚举整个分层图库。

## 按需打包实测

Flutter 会按图标裁剪未使用的数据。我们用 Flutter 3.47.6 和 `kubai_icons_flutter` 0.1.1，把同一个小应用分别构建成 Android arm64 和 iOS arm64 Release，并在编译后的原生二进制中逐个匹配图标。基线应用已添加包依赖，界面只显示两个空白组件。

| 应用用法 | 每个平台实际保留的图标数 | Android arm64 APK 大小 | 相对基线增量 |
| --- | ---: | ---: | ---: |
| 不引用图标 | 0 | 13.22 MiB | — |
| 只显示静态 `KubaiIcons.folder` | 1 | 13.41 MiB | 192 KiB |
| 静态文件夹和动态 `KubaiLineIcons.bell` | 2 | 13.41 MiB | 192 KiB |
| 在完整 `kubaiCatalog` 中动态查找 | 5,345 | 26.10 MiB | 12.88 MiB |

APK 增量包含公共渲染器和打包开销。每个入包的图标都会携带自身的动效数据。只显示静态图标时，这部分数据保持压缩，首次播放或指定 `progress` 时才解码。如果按钮只在几个图标之间切换，把对应的命名常量放进自己的列表或映射即可。

## 动效和外观

| 用法 | 效果 |
| --- | --- |
| `KubaiIcon(icon)` | 显示静止姿态。 |
| `KubaiIcon.animated(icon)` | 响应悬停和轻点，开关类图标可保持选中状态。 |
| `active: isOpen` | 从父组件驱动动效。分层和双色图标可以展开和收起，线性图标按上游定义播放一次或循环。 |
| `progress: 0.5` | 停在正向动画时间线的中点。取值 0 到 1，优先于 `active`。 |
| `size`、`color`、`badgeColor` | 尺寸和主色默认跟随 `IconTheme`，角标颜色可单独设置。 |
| `semanticLabel` | 给独立图标提供无障碍名称。用于按钮时，可以把说明放在按钮上。 |

自动动效遵循系统的“减少动态效果”设置。当前收录每种风格的默认画法。由于动效经过采样，阴影和内高光由 Flutter 画布绘制，含文字的图标使用平台字体，个别细节与网页原版可能略有差异。

## 运行图库

示例支持搜索图标名称、切换风格、换色和重播动效。

```sh
git clone https://github.com/Chevey339/kubai_icons_flutter.git
cd kubai_icons_flutter/example
flutter pub get
flutter run -d chrome
```

在 macOS 上也可以用 `flutter run -d macos` 打开原生图库。

## 生成和校验

生成器在构建时运行指定版本的上游 JavaScript 图标定义，记录路径、变换、透明度和时间，再交给 Flutter 画布绘制。每个图标的静态数据和动效数据分别压缩，首次播放时才解码动效。构建时采样的做法参考了 MyGo 社区移植。[Kubai Icons for MyGo](https://github.com/yldm-tech/mygo-kubai-icons)

在仓库根目录使用 Node 20.6 或更高版本执行以下命令，可以检查重新生成的内容是否与已提交的 Dart 文件一致。

```sh
npm ci --prefix tool
node tool/generate.mjs --check
flutter pub get
flutter test
```

更新上游版本后，使用 `node tool/generate.mjs` 写入新的图标数据。

## 署名与许可

Flutter 实现和上游图标定义均以 MIT 协议发布。再分发代码或图标数据的实质性部分时，请保留版权声明和许可文本。包内附有上游发布的原始许可证。[Flutter 包许可证](LICENSE) · [上游图标许可证原文](licenses/kubai-icons.txt) · [署名声明](NOTICE)

Kubai、Lumno 名称和标识的权利归各自权利人所有。上游网站及图标创作技能分别适用其各自的许可条款。[上游授权范围](https://github.com/kubai087/kubai-icons/blob/master/LICENSING.md)
