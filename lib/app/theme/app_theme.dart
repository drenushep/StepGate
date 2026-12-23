import 'package:material_ui/material_ui.dart';

/// Colours that carry meaning on the track, named after railway signals.
class SignalColors extends ThemeExtension<SignalColors> {
  const SignalColors({
    required this.clear,
    required this.caution,
    required this.stop,
    required this.track,
    required this.armStripe,
  });

  /// The step finished.
  final Color clear;

  /// The step waits, or its outcome is unknown.
  final Color caution;

  /// The step was rejected, refused or failed.
  final Color stop;

  final Color track;

  /// The dark stripes on the gate arm.
  final Color armStripe;

  @override
  SignalColors copyWith() => this;

  @override
  SignalColors lerp(SignalColors? other, double t) => other == null
      ? this
      : SignalColors(
          clear: Color.lerp(clear, other.clear, t)!,
          caution: Color.lerp(caution, other.caution, t)!,
          stop: Color.lerp(stop, other.stop, t)!,
          track: Color.lerp(track, other.track, t)!,
          armStripe: Color.lerp(armStripe, other.armStripe, t)!,
        );
}

extension SignalColorsContext on BuildContext {
  SignalColors get signals => Theme.of(this).extension<SignalColors>()!;
}

abstract final class AppTheme {
  static final light = _build(
    const ColorScheme.light(
      primary: Color(0xFF1D3F78),
      onPrimary: Colors.white,
      secondaryContainer: Color(0xFFD5E0F2),
      onSecondaryContainer: Color(0xFF16305C),
      surface: Colors.white,
      onSurface: Color(0xFF17212F),
      onSurfaceVariant: Color(0xFF4C596B),
      surfaceContainerLow: Color(0xFFEEF2F7),
      surfaceContainer: Color(0xFFE5EBF3),
      outline: Color(0xFF75839A),
      outlineVariant: Color(0xFFC9D2DE),
      error: Color(0xFFB3261E),
    ),
    const SignalColors(
      clear: Color(0xFF1B7A4B),
      caution: Color(0xFFF2AE1C),
      stop: Color(0xFFB3261E),
      track: Color(0xFFB4C0D0),
      armStripe: Color(0xFF17212F),
    ),
  );

  static final dark = _build(
    const ColorScheme.dark(
      primary: Color(0xFFA9C4F5),
      onPrimary: Color(0xFF0E2650),
      secondaryContainer: Color(0xFF2B4270),
      onSecondaryContainer: Color(0xFFDCE7FB),
      surface: Color(0xFF172233),
      onSurface: Color(0xFFE6ECF5),
      onSurfaceVariant: Color(0xFFB2BED0),
      surfaceContainerLow: Color(0xFF1F2C40),
      surfaceContainer: Color(0xFF26354C),
      outline: Color(0xFF8593A8),
      outlineVariant: Color(0xFF3C4B62),
      error: Color(0xFFFF9C93),
    ),
    const SignalColors(
      clear: Color(0xFF6FD3A0),
      caution: Color(0xFFF7BC3D),
      stop: Color(0xFFFF9C93),
      track: Color(0xFF4A5B75),
      armStripe: Color(0xFF3A2A00),
    ),
  );

  static ThemeData _build(ColorScheme colors, SignalColors signals) {
    final base = ThemeData(colorScheme: colors, fontFamily: 'Overpass');
    final text = base.textTheme;
    return base.copyWith(
      extensions: [signals],
      textTheme: text.copyWith(
        headlineSmall: text.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          height: 1.25,
        ),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: text.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        bodyLarge: text.bodyLarge?.copyWith(letterSpacing: 0, height: 1.45),
        bodyMedium: text.bodyMedium?.copyWith(letterSpacing: 0, height: 1.4),
        labelLarge: text.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
          fontSize: 15,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(
          fontFamily: 'Overpass',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: colors.onSurface,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: _buttonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(style: _buttonStyle),
    );
  }

  static final _buttonStyle = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
  );
}
