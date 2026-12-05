import 'dart:io';

import 'package:chameleon_icons/src/config/chameleon_config.dart';
import 'package:chameleon_icons/src/models/icon_density.dart';
import 'package:chameleon_icons/src/processor/image_processor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  group('ImageProcessor', () {
    late Directory tempDir;
    late File masterImageFile;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('chameleon_test_');

      // Create a dummy 512x512 PNG master icon
      final dummyImage = img.Image(width: 512, height: 512);
      img.fill(dummyImage, color: img.ColorRgba8(0, 128, 255, 255));
      final pngBytes = img.encodePng(dummyImage);

      final assetsDir = Directory('${tempDir.path}/assets/icons')
        ..createSync(recursive: true);
      masterImageFile = File('${assetsDir.path}/master.png')
        ..writeAsBytesSync(pngBytes);

      // Create Android res dirs
      Directory('${tempDir.path}/android/app/src/main/res')
          .createSync(recursive: true);

      // Create iOS Runner and AppIcon dirs
      Directory('${tempDir.path}/ios/Runner/Assets.xcassets/AppIcon.appiconset')
          .createSync(recursive: true);
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('generates all expected Android and iOS density assets', () {
      final config = ChameleonConfig(
        defaultIcon: IconConfig(
          key: 'default',
          name: 'MainActivityDefault',
          imagePath: 'assets/icons/master.png',
          isDefault: true,
        ),
        alternateIcons: [
          IconConfig(
            key: 'dark',
            name: 'MainActivityDark',
            imagePath: 'assets/icons/master.png',
            isDefault: false,
          ),
        ],
      );

      final processor = ImageProcessor(
        config: config,
        projectRoot: tempDir.path,
      );

      processor.process();

      // Verify Android densities for default icon
      final androidRes = '${tempDir.path}/android/app/src/main/res';
      for (final density in AndroidIconDensity.standardDensities) {
        expect(
          File('$androidRes/${density.folderName}/ic_launcher.png')
              .existsSync(),
          isTrue,
          reason: 'Missing default ${density.folderName}/ic_launcher.png',
        );
        expect(
          File('$androidRes/${density.folderName}/ic_launcher_dark.png')
              .existsSync(),
          isTrue,
          reason:
              'Missing alternate ${density.folderName}/ic_launcher_dark.png',
        );
      }

      // Verify iOS default icon
      expect(
        File(
          '${tempDir.path}/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          '${tempDir.path}/ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json',
        ).existsSync(),
        isTrue,
      );

      // Verify iOS alternate loose icons
      final runnerDir = '${tempDir.path}/ios/Runner';
      expect(File('$runnerDir/dark_icon@2x.png').existsSync(), isTrue);
      expect(File('$runnerDir/dark_icon@3x.png').existsSync(), isTrue);
      expect(File('$runnerDir/dark_icon~ipad@2x.png').existsSync(), isTrue);
      expect(File('$runnerDir/dark_icon~ipad-pro@2x.png').existsSync(), isTrue);
    });

    test('iOS icons have no alpha channel and use background_color_ios', () {
      // Fully transparent source with an opaque red square in the middle.
      final source = img.Image(width: 512, height: 512, numChannels: 4);
      img.fill(source, color: img.ColorRgba8(0, 0, 0, 0));
      img.fillRect(
        source,
        x1: 128,
        y1: 128,
        x2: 384,
        y2: 384,
        color: img.ColorRgba8(255, 0, 0, 255),
      );
      File('${tempDir.path}/assets/icons/transparent.png')
          .writeAsBytesSync(img.encodePng(source));

      final config = ChameleonConfig(
        defaultIcon: const IconConfig(
          key: 'default',
          name: 'MainActivityDefault',
          imagePath: 'assets/icons/transparent.png',
          isDefault: true,
        ),
        alternateIcons: const [
          IconConfig(
            key: 'dark',
            name: 'MainActivityDark',
            imagePath: 'assets/icons/transparent.png',
          ),
        ],
        iosBackgroundColor: '#102030',
      );

      ImageProcessor(config: config, projectRoot: tempDir.path).process();

      final outputs = [
        '${tempDir.path}/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
        '${tempDir.path}/ios/Runner/dark_icon@2x.png',
        '${tempDir.path}/ios/Runner/dark_icon~ipad-pro@2x.png',
      ];
      for (final path in outputs) {
        final out = img.decodePng(File(path).readAsBytesSync())!;
        expect(out.numChannels, 3, reason: '$path must not have alpha');
        final corner = out.getPixel(0, 0);
        expect([corner.r, corner.g, corner.b], [0x10, 0x20, 0x30]);
        final center = out.getPixel(out.width ~/ 2, out.height ~/ 2);
        expect([center.r, center.g, center.b], [255, 0, 0]);
      }

      // Android keeps transparency.
      final android = img.decodePng(
        File(
          '${tempDir.path}/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
        ).readAsBytesSync(),
      )!;
      expect(android.numChannels, 4);
      expect(android.getPixel(0, 0).a, 0);
    });

    test('generates adaptive icons with color and image backgrounds', () {
      final config = ChameleonConfig(
        defaultIcon: const IconConfig(
          key: 'default',
          name: 'MainActivityDefault',
          imagePath: 'assets/icons/master.png',
          isDefault: true,
          adaptiveForeground: 'assets/icons/master.png',
          adaptiveBackground: '#3DDC84',
        ),
        alternateIcons: const [
          IconConfig(
            key: 'dark',
            name: 'MainActivityDark',
            imagePath: 'assets/icons/master.png',
            adaptiveForeground: 'assets/icons/master.png',
            adaptiveBackground: 'assets/icons/master.png',
            adaptiveForegroundInset: 0,
          ),
          IconConfig(
            key: 'gold',
            name: 'MainActivityGold',
            imagePath: 'assets/icons/master.png',
          ),
        ],
      );

      ImageProcessor(config: config, projectRoot: tempDir.path).process();

      final res = '${tempDir.path}/android/app/src/main/res';
      const layerSizes = {
        'drawable-mdpi': 108,
        'drawable-hdpi': 162,
        'drawable-xhdpi': 216,
        'drawable-xxhdpi': 324,
        'drawable-xxxhdpi': 432,
      };
      layerSizes.forEach((folder, size) {
        for (final name in [
          'chameleon_ic_launcher_foreground',
          'chameleon_ic_launcher_dark_foreground',
          'chameleon_ic_launcher_dark_background',
        ]) {
          final file = File('$res/$folder/$name.png');
          expect(file.existsSync(), isTrue, reason: 'Missing $folder/$name');
          expect(img.decodePng(file.readAsBytesSync())!.width, size);
        }
        expect(
          File('$res/$folder/chameleon_ic_launcher_background.png')
              .existsSync(),
          isFalse,
          reason: 'Color backgrounds must not produce a PNG',
        );
      });

      final defaultXml = File('$res/mipmap-anydpi-v26/ic_launcher.xml')
          .readAsStringSync();
      expect(defaultXml, contains('@color/chameleon_ic_launcher_background'));
      expect(
        defaultXml,
        contains('@drawable/chameleon_ic_launcher_foreground'),
      );
      expect(defaultXml, contains('android:inset="16%"'));

      final darkXml = File('$res/mipmap-anydpi-v26/ic_launcher_dark.xml')
          .readAsStringSync();
      expect(
        darkXml,
        contains('@drawable/chameleon_ic_launcher_dark_background'),
      );
      expect(darkXml, contains('android:inset="0%"'));

      expect(
        File('$res/mipmap-anydpi-v26/ic_launcher_gold.xml').existsSync(),
        isFalse,
      );

      final colors = File('$res/values/chameleon_icons_colors.xml')
          .readAsStringSync();
      expect(
        colors,
        contains(
          '<color name="chameleon_ic_launcher_background">#3DDC84</color>',
        ),
      );
      expect(colors, isNot(contains('chameleon_ic_launcher_dark_background')));
    });

    test('removes its own stale adaptive files but keeps hand-made ones', () {
      final res = '${tempDir.path}/android/app/src/main/res';
      final anydpi = Directory('$res/mipmap-anydpi-v26')
        ..createSync(recursive: true);
      final foreignDefault = File('${anydpi.path}/ic_launcher.xml')
        ..writeAsStringSync('<adaptive-icon/>');
      final staleAlternate = File('${anydpi.path}/ic_launcher_dark.xml')
        ..writeAsStringSync(
          '<!-- Generated by chameleon_icons. Do not modify manually. -->\n<adaptive-icon/>',
        );
      final handMadeAlternate = File('${anydpi.path}/ic_launcher_gold.xml')
        ..writeAsStringSync('<adaptive-icon/>');
      final staleColors = File('$res/values/chameleon_icons_colors.xml')
        ..createSync(recursive: true);

      final config = ChameleonConfig(
        defaultIcon: const IconConfig(
          key: 'default',
          name: 'MainActivityDefault',
          imagePath: 'assets/icons/master.png',
          isDefault: true,
        ),
        alternateIcons: const [
          IconConfig(
            key: 'dark',
            name: 'MainActivityDark',
            imagePath: 'assets/icons/master.png',
          ),
          IconConfig(
            key: 'gold',
            name: 'MainActivityGold',
            imagePath: 'assets/icons/master.png',
          ),
        ],
      );

      ImageProcessor(config: config, projectRoot: tempDir.path).process();

      expect(foreignDefault.existsSync(), isTrue);
      expect(handMadeAlternate.existsSync(), isTrue);
      expect(staleAlternate.existsSync(), isFalse);
      expect(staleColors.existsSync(), isFalse);
    });

    test('throws ChameleonImageException when master image does not exist', () {
      final config = ChameleonConfig(
        defaultIcon: const IconConfig(
          key: 'default',
          name: 'MainActivityDefault',
          imagePath: 'non_existent_file.png',
          isDefault: true,
        ),
        alternateIcons: const [],
      );

      final processor = ImageProcessor(
        config: config,
        projectRoot: tempDir.path,
      );

      expect(
        () => processor.process(),
        throwsA(isA<ChameleonImageException>()),
      );
    });

    test(
      'throws ChameleonImageException when no platform directories exist',
      () {
        final emptyDir = Directory.systemTemp.createTempSync('empty_dir_');
        try {
          final config = ChameleonConfig(
            defaultIcon: IconConfig(
              key: 'default',
              name: 'MainActivityDefault',
              imagePath: masterImageFile.path,
              isDefault: true,
            ),
            alternateIcons: const [],
          );

          final processor = ImageProcessor(
            config: config,
            projectRoot: emptyDir.path,
          );

          expect(
            () => processor.process(),
            throwsA(isA<ChameleonImageException>()),
          );
        } finally {
          emptyDir.deleteSync(recursive: true);
        }
      },
    );
  });
}
