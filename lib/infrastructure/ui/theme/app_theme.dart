import 'package:hexa/domain/variants/hexa_lines/hex_color.dart';
import 'package:material_ui/material_ui.dart';

/// High-contrast hex board and tile color tokens shared across light and dark
/// Material 3 themes.
@immutable
final class HexaPalette extends ThemeExtension<HexaPalette> {
  final Color hexOutline;
  final Color emptyCellFill;
  final Map<HexColor, Color> tileColors;

  const HexaPalette({
    required this.hexOutline,
    required this.emptyCellFill,
    required this.tileColors,
  });

  static const HexaPalette light = HexaPalette(
    hexOutline: Color(0xFF475569),
    emptyCellFill: Color(0xFFE2E8F0),
    tileColors: <HexColor, Color>{
      HexColor.red: Color(0xFFDC2626),
      HexColor.orange: Color(0xFFEA580C),
      HexColor.yellow: Color(0xFFCA8A04),
      HexColor.green: Color(0xFF16A34A),
      HexColor.cyan: Color(0xFF0891B2),
      HexColor.blue: Color(0xFF2563EB),
      HexColor.purple: Color(0xFF7C3AED),
    },
  );

  static const HexaPalette dark = HexaPalette(
    hexOutline: Color(0xFF4F7060),
    emptyCellFill: Color(0xFF15261E),
    tileColors: <HexColor, Color>{
      HexColor.red: Color(0xFFF87171),
      HexColor.orange: Color(0xFFFB923C),
      HexColor.yellow: Color(0xFFFACC15),
      HexColor.green: Color(0xFF4ADE80),
      HexColor.cyan: Color(0xFF22D3EE),
      HexColor.blue: Color(0xFF60A5FA),
      HexColor.purple: Color(0xFFA78BFA),
    },
  );

  Color colorFor(HexColor color) => tileColors[color]!;

  @override
  HexaPalette copyWith({
    Color? hexOutline,
    Color? emptyCellFill,
    Map<HexColor, Color>? tileColors,
  }) => HexaPalette(
    hexOutline: hexOutline ?? this.hexOutline,
    emptyCellFill: emptyCellFill ?? this.emptyCellFill,
    tileColors: tileColors ?? this.tileColors,
  );

  @override
  HexaPalette lerp(covariant ThemeExtension<HexaPalette>? other, double t) {
    if (other is! HexaPalette) return this;
    return HexaPalette(
      hexOutline: Color.lerp(hexOutline, other.hexOutline, t) ?? hexOutline,
      emptyCellFill:
          Color.lerp(emptyCellFill, other.emptyCellFill, t) ?? emptyCellFill,
      tileColors: <HexColor, Color>{
        for (final color in HexColor.values)
          color:
              Color.lerp(tileColors[color], other.tileColors[color], t) ??
              tileColors[color]!,
      },
    );
  }
}

/// Foreground and background color pair for a single Hexa Merge tile tier.
@immutable
final class HexaMergeTileStyle {
  final Color background;
  final Color foreground;

  const HexaMergeTileStyle({
    required this.background,
    required this.foreground,
  });

  HexaMergeTileStyle lerp(HexaMergeTileStyle other, double t) =>
      HexaMergeTileStyle(
        background: Color.lerp(background, other.background, t) ?? background,
        foreground: Color.lerp(foreground, other.foreground, t) ?? foreground,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HexaMergeTileStyle &&
          other.background == background &&
          other.foreground == foreground;

  @override
  int get hashCode => Object.hash(background, foreground);
}

/// Dedicated Material 3 light and dark power-of-two tile color and foreground
/// text contrast palette (`2` through `2048+`) for Hexa Merge.
@immutable
final class HexaMergePalette extends ThemeExtension<HexaMergePalette> {
  final Map<int, HexaMergeTileStyle> tileStyles;
  final HexaMergeTileStyle overflowStyle;

  const HexaMergePalette({
    required this.tileStyles,
    required this.overflowStyle,
  });

  static const HexaMergePalette light = HexaMergePalette(
    tileStyles: <int, HexaMergeTileStyle>{
      2: HexaMergeTileStyle(
        background: Color(0xFFF1F5F9),
        foreground: Color(0xFF0F172A),
      ),
      4: HexaMergeTileStyle(
        background: Color(0xFFE0F2FE),
        foreground: Color(0xFF0C4A6E),
      ),
      8: HexaMergeTileStyle(
        background: Color(0xFFFED7AA),
        foreground: Color(0xFF7C2D12),
      ),
      16: HexaMergeTileStyle(
        background: Color(0xFFFDBA74),
        foreground: Color(0xFF431407),
      ),
      32: HexaMergeTileStyle(
        background: Color(0xFFC2410C),
        foreground: Color(0xFFFFFFFF),
      ),
      64: HexaMergeTileStyle(
        background: Color(0xFFB91C1C),
        foreground: Color(0xFFFFFFFF),
      ),
      128: HexaMergeTileStyle(
        background: Color(0xFFFEF08A),
        foreground: Color(0xFF713F12),
      ),
      256: HexaMergeTileStyle(
        background: Color(0xFFFDE047),
        foreground: Color(0xFF422006),
      ),
      512: HexaMergeTileStyle(
        background: Color(0xFF0F766E),
        foreground: Color(0xFFFFFFFF),
      ),
      1024: HexaMergeTileStyle(
        background: Color(0xFF1D4ED8),
        foreground: Color(0xFFFFFFFF),
      ),
      2048: HexaMergeTileStyle(
        background: Color(0xFF6D28D9),
        foreground: Color(0xFFFFFFFF),
      ),
    },
    overflowStyle: HexaMergeTileStyle(
      background: Color(0xFF0F172A),
      foreground: Color(0xFFFDE047),
    ),
  );

  static const HexaMergePalette dark = HexaMergePalette(
    tileStyles: <int, HexaMergeTileStyle>{
      2: HexaMergeTileStyle(
        background: Color(0xFF334155),
        foreground: Color(0xFFF8FAFC),
      ),
      4: HexaMergeTileStyle(
        background: Color(0xFF075985),
        foreground: Color(0xFFF0F9FF),
      ),
      8: HexaMergeTileStyle(
        background: Color(0xFF9A3412),
        foreground: Color(0xFFFFF7ED),
      ),
      16: HexaMergeTileStyle(
        background: Color(0xFFC2410C),
        foreground: Color(0xFFFFFFFF),
      ),
      32: HexaMergeTileStyle(
        background: Color(0xFFB91C1C),
        foreground: Color(0xFFFFFFFF),
      ),
      64: HexaMergeTileStyle(
        background: Color(0xFF991B1B),
        foreground: Color(0xFFFEF2F2),
      ),
      128: HexaMergeTileStyle(
        background: Color(0xFFFDE047),
        foreground: Color(0xFF422006),
      ),
      256: HexaMergeTileStyle(
        background: Color(0xFFFACC15),
        foreground: Color(0xFF422006),
      ),
      512: HexaMergeTileStyle(
        background: Color(0xFF2DD4BF),
        foreground: Color(0xFF042F2E),
      ),
      1024: HexaMergeTileStyle(
        background: Color(0xFF60A5FA),
        foreground: Color(0xFF0F172A),
      ),
      2048: HexaMergeTileStyle(
        background: Color(0xFFC084FC),
        foreground: Color(0xFF1E1B4B),
      ),
    },
    overflowStyle: HexaMergeTileStyle(
      background: Color(0xFFF8FAFC),
      foreground: Color(0xFF0F172A),
    ),
  );

  HexaMergeTileStyle styleFor(int value) => tileStyles[value] ?? overflowStyle;

  @override
  HexaMergePalette copyWith({
    Map<int, HexaMergeTileStyle>? tileStyles,
    HexaMergeTileStyle? overflowStyle,
  }) => HexaMergePalette(
    tileStyles: tileStyles ?? this.tileStyles,
    overflowStyle: overflowStyle ?? this.overflowStyle,
  );

  @override
  HexaMergePalette lerp(
    covariant ThemeExtension<HexaMergePalette>? other,
    double t,
  ) {
    if (other is! HexaMergePalette) return this;
    final keys = <int>{...tileStyles.keys, ...other.tileStyles.keys};
    return HexaMergePalette(
      tileStyles: <int, HexaMergeTileStyle>{
        for (final key in keys)
          key: (tileStyles[key] ?? overflowStyle).lerp(
            other.tileStyles[key] ?? other.overflowStyle,
            t,
          ),
      },
      overflowStyle: overflowStyle.lerp(other.overflowStyle, t),
    );
  }
}

/// Cold accent role assigned to a variant card on the Home menu.
enum VariantAccentRole { green, blue, purple, neutral }

/// Container, border, and foreground colors for a status pill badge.
@immutable
final class StatusBadgeColors {
  final Color background;
  final Color border;
  final Color foreground;

  const StatusBadgeColors({
    required this.background,
    required this.border,
    required this.foreground,
  });

  StatusBadgeColors lerp(StatusBadgeColors other, double t) =>
      StatusBadgeColors(
        background: Color.lerp(background, other.background, t) ?? background,
        border: Color.lerp(border, other.border, t) ?? border,
        foreground: Color.lerp(foreground, other.foreground, t) ?? foreground,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StatusBadgeColors &&
          other.background == background &&
          other.border == border &&
          other.foreground == foreground;

  @override
  int get hashCode => Object.hash(background, border, foreground);
}

/// Container, foreground, and border colors for a menu variant accent.
@immutable
final class VariantAccentColors {
  final Color container;
  final Color foreground;
  final Color border;

  const VariantAccentColors({
    required this.container,
    required this.foreground,
    required this.border,
  });

  VariantAccentColors lerp(VariantAccentColors other, double t) =>
      VariantAccentColors(
        container: Color.lerp(container, other.container, t) ?? container,
        foreground: Color.lerp(foreground, other.foreground, t) ?? foreground,
        border: Color.lerp(border, other.border, t) ?? border,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VariantAccentColors &&
          other.container == container &&
          other.foreground == foreground &&
          other.border == border;

  @override
  int get hashCode => Object.hash(container, foreground, border);
}

/// Rank tier and highlighted-standing color tokens for the Leaderboard screen.
@immutable
final class LeaderboardRankColors {
  final Color gold;
  final Color silver;
  final Color copper;
  final Color neutral;
  final Color standingBorder;
  final Color standingSubtitle;
  final Color standingBadgeBackground;
  final Color standingBadgeForeground;

  const LeaderboardRankColors({
    required this.gold,
    required this.silver,
    required this.copper,
    required this.neutral,
    required this.standingBorder,
    required this.standingSubtitle,
    required this.standingBadgeBackground,
    required this.standingBadgeForeground,
  });

  /// Returns gold for 1st, greyish/silver for 2nd, copper for 3rd, and neutral
  /// for all remaining ranks.
  Color colorForRank(int rank) => switch (rank) {
    1 => gold,
    2 => silver,
    3 => copper,
    _ => neutral,
  };

  LeaderboardRankColors lerp(LeaderboardRankColors other, double t) =>
      LeaderboardRankColors(
        gold: Color.lerp(gold, other.gold, t) ?? gold,
        silver: Color.lerp(silver, other.silver, t) ?? silver,
        copper: Color.lerp(copper, other.copper, t) ?? copper,
        neutral: Color.lerp(neutral, other.neutral, t) ?? neutral,
        standingBorder:
            Color.lerp(standingBorder, other.standingBorder, t) ??
            standingBorder,
        standingSubtitle:
            Color.lerp(standingSubtitle, other.standingSubtitle, t) ??
            standingSubtitle,
        standingBadgeBackground:
            Color.lerp(
              standingBadgeBackground,
              other.standingBadgeBackground,
              t,
            ) ??
            standingBadgeBackground,
        standingBadgeForeground:
            Color.lerp(
              standingBadgeForeground,
              other.standingBadgeForeground,
              t,
            ) ??
            standingBadgeForeground,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LeaderboardRankColors &&
          other.gold == gold &&
          other.silver == silver &&
          other.copper == copper &&
          other.neutral == neutral &&
          other.standingBorder == standingBorder &&
          other.standingSubtitle == standingSubtitle &&
          other.standingBadgeBackground == standingBadgeBackground &&
          other.standingBadgeForeground == standingBadgeForeground;

  @override
  int get hashCode => Object.hash(
    gold,
    silver,
    copper,
    neutral,
    standingBorder,
    standingSubtitle,
    standingBadgeBackground,
    standingBadgeForeground,
  );
}

/// Dedicated semantic UI tokens for connectivity badges, menu variant accents,
/// Hexa Fit board silhouette contrast, live HUD stars, endless HUD highlights,
/// and Leaderboard rank tiers.
@immutable
final class HexaUiTokens extends ThemeExtension<HexaUiTokens> {
  final StatusBadgeColors offlineBadge;
  final StatusBadgeColors onlineBadge;
  final Map<VariantAccentRole, VariantAccentColors> variantAccents;
  final Color fitShapeEmptyFill;
  final Color mutedHexOutline;
  final Color starActive;
  final Color starInactive;
  final Color streakActive;
  final Color streakInactive;
  final Color targetHighlight;
  final Color scoreGainHighlight;
  final LeaderboardRankColors leaderboardRankColors;

  const HexaUiTokens({
    required this.offlineBadge,
    required this.onlineBadge,
    required this.variantAccents,
    required this.fitShapeEmptyFill,
    required this.mutedHexOutline,
    required this.starActive,
    required this.starInactive,
    required this.streakActive,
    required this.streakInactive,
    required this.targetHighlight,
    required this.scoreGainHighlight,
    required this.leaderboardRankColors,
  });

  static const HexaUiTokens light = HexaUiTokens(
    offlineBadge: StatusBadgeColors(
      background: Color(0xFFFBE9D7),
      border: Color(0xFFE3B78E),
      foreground: Color(0xFF8A4614),
    ),
    onlineBadge: StatusBadgeColors(
      background: Color(0xFFDBEAFE),
      border: Color(0xFF93C5FD),
      foreground: Color(0xFF1D4ED8),
    ),
    variantAccents: <VariantAccentRole, VariantAccentColors>{
      VariantAccentRole.green: VariantAccentColors(
        container: Color(0xFFD1FAE5),
        foreground: Color(0xFF047857),
        border: Color(0xFF6EE7B7),
      ),
      VariantAccentRole.blue: VariantAccentColors(
        container: Color(0xFFDBEAFE),
        foreground: Color(0xFF1D4ED8),
        border: Color(0xFF93C5FD),
      ),
      VariantAccentRole.purple: VariantAccentColors(
        container: Color(0xFFEDE9FE),
        foreground: Color(0xFF6D28D9),
        border: Color(0xFFC4B5FD),
      ),
      VariantAccentRole.neutral: VariantAccentColors(
        container: Color(0xFFE2EFE9),
        foreground: Color(0xFF0F7659),
        border: Color(0xFFA7C9BA),
      ),
    },
    fitShapeEmptyFill: Color(0xFFC5D2DE),
    mutedHexOutline: Color(0xFFD2DDD7),
    starActive: Color(0xFFD97706),
    starInactive: Color(0xFF9AB0A5),
    streakActive: Color(0xFFD97706),
    streakInactive: Color(0xFF435B50),
    targetHighlight: Color(0xFF0F7659),
    scoreGainHighlight: Color(0xFF047857),
    leaderboardRankColors: LeaderboardRankColors(
      gold: Color(0xFFA16207),
      silver: Color(0xFF4E615A),
      copper: Color(0xFF9A4D22),
      neutral: Color(0xFF6B7F75),
      standingBorder: Color(0xFF2E9570),
      standingSubtitle: Color(0xFF0F7659),
      standingBadgeBackground: Color(0xFFA7E8CE),
      standingBadgeForeground: Color(0xFF053829),
    ),
  );

  static const HexaUiTokens dark = HexaUiTokens(
    offlineBadge: StatusBadgeColors(
      background: Color(0xFF2D1E12),
      border: Color(0xFF6B4223),
      foreground: Color(0xFFF0A765),
    ),
    onlineBadge: StatusBadgeColors(
      background: Color(0xFF10243A),
      border: Color(0xFF25507D),
      foreground: Color(0xFF60A5FA),
    ),
    variantAccents: <VariantAccentRole, VariantAccentColors>{
      VariantAccentRole.green: VariantAccentColors(
        container: Color(0xFF113528),
        foreground: Color(0xFF4ADE80),
        border: Color(0xFF22694E),
      ),
      VariantAccentRole.blue: VariantAccentColors(
        container: Color(0xFF102845),
        foreground: Color(0xFF60A5FA),
        border: Color(0xFF235286),
      ),
      VariantAccentRole.purple: VariantAccentColors(
        container: Color(0xFF261844),
        foreground: Color(0xFFA78BFA),
        border: Color(0xFF4B3085),
      ),
      VariantAccentRole.neutral: VariantAccentColors(
        container: Color(0xFF163228),
        foreground: Color(0xFFA7F3D0),
        border: Color(0xFF2B5B4A),
      ),
    },
    fitShapeEmptyFill: Color(0xFF274336),
    mutedHexOutline: Color(0xFF1A2D23),
    starActive: Color(0xFFFBBF24),
    starInactive: Color(0xFF4B6659),
    streakActive: Color(0xFFF5A25D),
    streakInactive: Color(0xFF9BB4A7),
    targetHighlight: Color(0xFF86EFAC),
    scoreGainHighlight: Color(0xFF4ADE80),
    leaderboardRankColors: LeaderboardRankColors(
      gold: Color(0xFFE2B96F),
      silver: Color(0xFFC4D1CB),
      copper: Color(0xFFD48A5C),
      neutral: Color(0xFF758E82),
      standingBorder: Color(0xFF3A7358),
      standingSubtitle: Color(0xFF81C7A3),
      standingBadgeBackground: Color(0xFF285542),
      standingBadgeForeground: Color(0xFFD1FAE5),
    ),
  );

  static HexaUiTokens of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<HexaUiTokens>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  VariantAccentColors accentFor(VariantAccentRole role) =>
      variantAccents[role] ?? variantAccents[VariantAccentRole.neutral]!;

  @override
  HexaUiTokens copyWith({
    StatusBadgeColors? offlineBadge,
    StatusBadgeColors? onlineBadge,
    Map<VariantAccentRole, VariantAccentColors>? variantAccents,
    Color? fitShapeEmptyFill,
    Color? mutedHexOutline,
    Color? starActive,
    Color? starInactive,
    Color? streakActive,
    Color? streakInactive,
    Color? targetHighlight,
    Color? scoreGainHighlight,
    LeaderboardRankColors? leaderboardRankColors,
  }) => HexaUiTokens(
    offlineBadge: offlineBadge ?? this.offlineBadge,
    onlineBadge: onlineBadge ?? this.onlineBadge,
    variantAccents: variantAccents ?? this.variantAccents,
    fitShapeEmptyFill: fitShapeEmptyFill ?? this.fitShapeEmptyFill,
    mutedHexOutline: mutedHexOutline ?? this.mutedHexOutline,
    starActive: starActive ?? this.starActive,
    starInactive: starInactive ?? this.starInactive,
    streakActive: streakActive ?? this.streakActive,
    streakInactive: streakInactive ?? this.streakInactive,
    targetHighlight: targetHighlight ?? this.targetHighlight,
    scoreGainHighlight: scoreGainHighlight ?? this.scoreGainHighlight,
    leaderboardRankColors:
        leaderboardRankColors ?? this.leaderboardRankColors,
  );

  @override
  HexaUiTokens lerp(covariant ThemeExtension<HexaUiTokens>? other, double t) {
    if (other is! HexaUiTokens) return this;
    return HexaUiTokens(
      offlineBadge: offlineBadge.lerp(other.offlineBadge, t),
      onlineBadge: onlineBadge.lerp(other.onlineBadge, t),
      variantAccents: <VariantAccentRole, VariantAccentColors>{
        for (final role in VariantAccentRole.values)
          role: accentFor(role).lerp(other.accentFor(role), t),
      },
      fitShapeEmptyFill:
          Color.lerp(fitShapeEmptyFill, other.fitShapeEmptyFill, t) ??
          fitShapeEmptyFill,
      mutedHexOutline:
          Color.lerp(mutedHexOutline, other.mutedHexOutline, t) ??
          mutedHexOutline,
      starActive: Color.lerp(starActive, other.starActive, t) ?? starActive,
      starInactive:
          Color.lerp(starInactive, other.starInactive, t) ?? starInactive,
      streakActive:
          Color.lerp(streakActive, other.streakActive, t) ?? streakActive,
      streakInactive:
          Color.lerp(streakInactive, other.streakInactive, t) ?? streakInactive,
      targetHighlight:
          Color.lerp(targetHighlight, other.targetHighlight, t) ??
          targetHighlight,
      scoreGainHighlight:
          Color.lerp(scoreGainHighlight, other.scoreGainHighlight, t) ??
          scoreGainHighlight,
      leaderboardRankColors: leaderboardRankColors.lerp(
        other.leaderboardRankColors,
        t,
      ),
    );
  }
}

/// Application Material 3 light and dark themes (`ThemeMode.system`).
abstract final class AppTheme {
  /// Standard rounded-rectangle corner radius shared across app buttons.
  static const double buttonBorderRadius = 14.0;

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0F7659),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFCFF6E7),
    onPrimaryContainer: Color(0xFF053829),
    secondary: Color(0xFF3D5E52),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFD8E9E1),
    onSecondaryContainer: Color(0xFF142E24),
    tertiary: Color(0xFFB45309),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFFEF3C7),
    onTertiaryContainer: Color(0xFF451A03),
    error: Color(0xFFDC2626),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFEE2E2),
    onErrorContainer: Color(0xFF7F1D1D),
    surface: Color(0xFFF4F8F5),
    onSurface: Color(0xFF0E1F18),
    onSurfaceVariant: Color(0xFF435B50),
    outline: Color(0xFF738B80),
    outlineVariant: Color(0xFFC3D4CB),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF13261E),
    onInverseSurface: Color(0xFFEAF4EE),
    inversePrimary: Color(0xFFA7F3D0),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFEDF3EF),
    surfaceContainer: Color(0xFFE5EFE9),
    surfaceContainerHigh: Color(0xFFDCE8E1),
    surfaceContainerHighest: Color(0xFFD2E1D8),
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFA7F3D0),
    onPrimary: Color(0xFF04261B),
    primaryContainer: Color(0xFF134434),
    onPrimaryContainer: Color(0xFFA7F3D0),
    secondary: Color(0xFF9BC2B2),
    onSecondary: Color(0xFF0E251C),
    secondaryContainer: Color(0xFF1C352B),
    onSecondaryContainer: Color(0xFFD1EAE0),
    tertiary: Color(0xFFFBBF24),
    onTertiary: Color(0xFF332100),
    tertiaryContainer: Color(0xFF4A3408),
    onTertiaryContainer: Color(0xFFFDE68A),
    error: Color(0xFFF87171),
    onError: Color(0xFF450A0A),
    errorContainer: Color(0xFF5C1919),
    onErrorContainer: Color(0xFFFECACA),
    surface: Color(0xFF0A1410),
    onSurface: Color(0xFFECF6F0),
    onSurfaceVariant: Color(0xFF9BB4A7),
    outline: Color(0xFF3F5C4E),
    outlineVariant: Color(0xFF23382E),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFFEAF4EE),
    onInverseSurface: Color(0xFF13261E),
    inversePrimary: Color(0xFF0F7659),
    surfaceContainerLowest: Color(0xFF060D0A),
    surfaceContainerLow: Color(0xFF101C16),
    surfaceContainer: Color(0xFF14241C),
    surfaceContainerHigh: Color(0xFF1B2E24),
    surfaceContainerHighest: Color(0xFF233A2E),
  );

  static ThemeData light() => _buildTheme(
    scheme: _lightScheme,
    extensions: const <ThemeExtension<dynamic>>[
      HexaPalette.light,
      HexaMergePalette.light,
      HexaUiTokens.light,
    ],
  );

  static ThemeData dark() => _buildTheme(
    scheme: _darkScheme,
    extensions: const <ThemeExtension<dynamic>>[
      HexaPalette.dark,
      HexaMergePalette.dark,
      HexaUiTokens.dark,
    ],
  );

  static ThemeData _buildTheme({
    required ColorScheme scheme,
    required List<ThemeExtension<dynamic>> extensions,
  }) {
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(buttonBorderRadius),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: buttonShape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: buttonShape),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: buttonShape),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(shape: buttonShape),
      ),
      extensions: extensions,
    );
  }
}
