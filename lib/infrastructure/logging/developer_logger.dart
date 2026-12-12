import 'dart:developer' as developer;

import 'package:hexa/application/application.dart';

/// Writes one entry to a developer log.
typedef DeveloperLogSink = void Function(
  String message, {
  required int level,
  required String name,
});

/// [ILogger] writing to the platform developer log (`dart:developer`), seen
/// in DevTools and `flutter logs`, never by players (RNF-08, ADR-0013).
final class DeveloperLogger implements ILogger {
  /// `package:logging` levels understood by DevTools.
  static const int _warningLevel = 900;
  static const int _severeLevel = 1000;
  static const String _name = 'hexa';

  final DeveloperLogSink _sink;

  DeveloperLogger({DeveloperLogSink? sink}) : _sink = sink ?? _developerLog;

  @override
  void warning(String message) =>
      _sink(message, level: _warningLevel, name: _name);

  @override
  void error(String message) =>
      _sink(message, level: _severeLevel, name: _name);

  static void _developerLog(
    String message, {
    required int level,
    required String name,
  }) => developer.log(message, level: level, name: name);
}
