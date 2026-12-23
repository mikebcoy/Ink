import 'package:flutter/material.dart';

import 'storage.dart';

class InkPalette {
  final String id;
  final String name;
  final Color primary;
  final Color background;
  final Color surface;
  final Brightness brightness;

  const InkPalette({
    required this.id,
    required this.name,
    required this.primary,
    required this.background,
    required this.surface,
    this.brightness = Brightness.light,
  });

  Color get secondary => _rotateHue(primary, 90);
  Color get tertiary => _rotateHue(primary, 180);
  Color get highlight => _rotateHue(primary, 270);

  ColorScheme get colorScheme {
    final generated = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
    );
    return generated.copyWith(
      primary: primary,
      onPrimary: _onColor(primary),
      secondary: secondary,
      onSecondary: _onColor(secondary),
      tertiary: tertiary,
      onTertiary: _onColor(tertiary),
      surface: surface,
    );
  }

  static Color _rotateHue(Color color, double degrees) {
    final hsl = HSLColor.fromColor(color);
    return hsl.withHue((hsl.hue + degrees) % 360).toColor();
  }

  static Color _onColor(Color color) =>
      color.computeLuminance() > 0.42 ? const Color(0xff171717) : Colors.white;

  static InkPalette customFromHue(double hue) {
    final seed = HSLColor.fromAHSL(1, hue % 360, 0.52, 0.42).toColor();
    return InkPalette(
      id: 'custom-${seed.toARGB32()}',
      name: '自定义色',
      primary: seed,
      background: const Color(0xfff7f5f0),
      surface: const Color(0xfffffdf8),
    );
  }

  static const List<InkPalette> presets = [
    InkPalette(
      id: 'paper',
      name: '纸墨',
      primary: Color(0xff66584b),
      background: Color(0xfff7f5f0),
      surface: Color(0xfffffdf8),
    ),
    InkPalette(
      id: 'lavender',
      name: '雾紫',
      primary: Color(0xff6a62e8),
      background: Color(0xfff7f6fc),
      surface: Color(0xffffffff),
    ),
    InkPalette(
      id: 'ocean',
      name: '海盐',
      primary: Color(0xff287a91),
      background: Color(0xfff1f7f8),
      surface: Color(0xffffffff),
    ),
    InkPalette(
      id: 'forest',
      name: '松林',
      primary: Color(0xff55735b),
      background: Color(0xfff3f7f2),
      surface: Color(0xffffffff),
    ),
    InkPalette(
      id: 'sunset',
      name: '暖橘',
      primary: Color(0xffbf654e),
      background: Color(0xfffff6f1),
      surface: Color(0xffffffff),
    ),
    InkPalette(
      id: 'midnight',
      name: '夜航',
      primary: Color(0xffa8a1ff),
      background: Color(0xff191a22),
      surface: Color(0xff242630),
      brightness: Brightness.dark,
    ),
  ];
}

class ThemeManager {
  static final ValueNotifier<InkPalette> palette = ValueNotifier(
    InkPalette.presets.first,
  );
  static List<InkPalette> get palettes => InkPalette.presets;

  static InkPalette? _findPalette(String? id) {
    for (final preset in InkPalette.presets) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  static InkPalette? _findByPrimary(int value) {
    for (final preset in InkPalette.presets) {
      if (preset.primary.toARGB32() == value) return preset;
    }
    return null;
  }

  static Future<void> init() async {
    final data = await readStorage();
    final theme = data['theme'];
    if (theme is! Map) return;

    final paletteId = theme['paletteId']?.toString();
    final savedPalette = _findPalette(paletteId);
    if (savedPalette != null) {
      palette.value = savedPalette;
      return;
    }

    final rawPrimary = theme['primary'];
    final primaryValue = rawPrimary is int
        ? rawPrimary
        : int.tryParse(rawPrimary?.toString() ?? '');
    if (primaryValue != null) {
      final matchingPalette = _findByPrimary(primaryValue);
      if (matchingPalette != null) {
        palette.value = matchingPalette;
      } else {
        final color = Color(primaryValue);
        final hsl = HSLColor.fromColor(color);
        palette.value = InkPalette.customFromHue(hsl.hue).copyWithSeed(color);
      }
    }
  }

  static Future<void> setPalette(InkPalette selected) async {
    final data = await readStorage();
    data['theme'] = {
      'paletteId': selected.id,
      'primary': selected.primary.toARGB32(),
    };
    await writeStorage(data);
    palette.value = selected;
  }
}

extension on InkPalette {
  InkPalette copyWithSeed(Color seed) => InkPalette(
    id: 'custom-${seed.toARGB32()}',
    name: name,
    primary: seed,
    background: background,
    surface: surface,
    brightness: brightness,
  );
}
