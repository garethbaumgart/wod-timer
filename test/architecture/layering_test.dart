// Pure Dart: reads lib/ and the watch sources from disk, no Flutter binding.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Import rules for lib/. A file's layer is the first of `domain`,
/// `application`, `infrastructure` or `presentation` in its path; files in
/// none (main.dart, injection.dart, core/review) are not checked.
/// Generated files (*.g.dart, *.freezed.dart, injection.config.dart) are
/// skipped, so this runs the same with or without them.

const _layers = ['domain', 'application', 'infrastructure', 'presentation'];

/// Domain may import only these, plus any other domain file.
const _domainAllowed = [
  'dart:core',
  'dart:async',
  'dart:math',
  'dart:collection',
  'package:fpdart/',
  'package:freezed_annotation/',
  'package:meta/',
  'package:uuid/',
];

/// Packages presentation must reach only through application providers.
const _presentationForbiddenPackages = [
  'package:shared_preferences/',
  'package:get_it/',
  'package:audioplayers/',
  'package:audio_session/',
];

/// Infrastructure files application may import: the ports (which live in
/// infrastructure today) and the telemetry facade.
const _applicationMayUse = [
  'lib/core/infrastructure/audio/i_audio_service.dart',
  'lib/core/infrastructure/haptic/i_haptic_service.dart',
  'lib/features/timer/infrastructure/services/i_timer_engine.dart',
  'lib/core/infrastructure/telemetry/telemetry.dart',
];

/// BASELINE, frozen 13 Dec 2026: application -> infrastructure edges that
/// existed before this rule. Shrink it when you remove one; never add to it.
const _applicationToInfrastructureBaseline = <String>{
  // Both build the concrete engine; a provider in infrastructure would fix it.
  'lib/features/session/application/todays_wod_controller.dart -> lib/features/timer/infrastructure/services/timer_engine.dart',
  'lib/features/timer/application/providers/timer_providers.dart -> lib/features/timer/infrastructure/services/timer_engine.dart',
};

/// BASELINE, frozen 13 Dec 2026: presentation edges that break the rule.
/// Shrink it when you remove one; never add to it.
const _presentationBaseline = <String>{
  // The Settings page reads the telemetry facade directly.
  'lib/core/presentation/pages/settings_page.dart -> lib/core/infrastructure/telemetry/telemetry.dart',
};

class _Edge {
  _Edge(this.from, this.to);
  final String from;
  final String to;
  @override
  String toString() => '$from -> $to';
}

String? _layerOf(String path) {
  for (final segment in path.split('/')) {
    if (_layers.contains(segment)) return segment;
  }
  return null;
}

bool _isGenerated(String path) =>
    path.endsWith('.g.dart') ||
    path.endsWith('.freezed.dart') ||
    path.endsWith('injection.config.dart');

final _directive = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

/// Every import/export in hand-written lib/ files. Own-package and relative
/// URIs resolve to `lib/...` paths; others stay as written.
List<_Edge> _edges() {
  final edges = <_Edge>[];
  final files =
      Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => f.path.replaceAll(r'\', '/'))
          .where((p) => p.endsWith('.dart') && !_isGenerated(p))
          .toList()
        ..sort();
  for (final path in files) {
    final source = File(path).readAsStringSync();
    for (final m in _directive.allMatches(source)) {
      edges.add(_Edge(path, _resolve(path, m.group(1)!)));
    }
  }
  return edges;
}

String _resolve(String from, String uri) {
  if (uri.startsWith('package:wod_timer/')) {
    return 'lib/${uri.substring('package:wod_timer/'.length)}';
  }
  if (uri.contains(':')) return uri;
  final parts = from.split('/')..removeLast();
  for (final segment in uri.split('/')) {
    if (segment == '..') {
      parts.removeLast();
    } else if (segment != '.') {
      parts.add(segment);
    }
  }
  return parts.join('/');
}

void main() {
  final edges = _edges();

  test('lib/ has hand-written Dart files to check', () {
    expect(edges, isNotEmpty, reason: 'Run from the repo root.');
  });

  test('domain imports only dart:, fpdart, freezed_annotation, meta, uuid '
      'and other domain files', () {
    final bad = edges.where((e) {
      if (_layerOf(e.from) != 'domain') return false;
      if (e.to.startsWith('lib/')) return _layerOf(e.to) != 'domain';
      return !_domainAllowed.any(e.to.startsWith);
    }).toList();
    expect(
      bad,
      isEmpty,
      reason:
          'Domain stays pure Dart: no Flutter, no plugins, no other layer. '
          'Move the code that needs it to application or infrastructure.',
    );
  });

  test('infrastructure never imports application or presentation', () {
    final bad = edges.where((e) {
      if (_layerOf(e.from) != 'infrastructure') return false;
      final to = _layerOf(e.to);
      return to == 'application' || to == 'presentation';
    }).toList();
    expect(
      bad,
      isEmpty,
      reason:
          'Dependencies point inward. Infrastructure implements ports; it '
          'must not reach up into application or presentation.',
    );
  });

  test('presentation never imports infrastructure or storage, DI and audio '
      'packages', () {
    final found = edges
        .where((e) {
          if (_layerOf(e.from) != 'presentation') return false;
          return _layerOf(e.to) == 'infrastructure' ||
              _presentationForbiddenPackages.any(e.to.startsWith);
        })
        .map((e) => e.toString())
        .toSet();
    expect(
      found.difference(_presentationBaseline),
      isEmpty,
      reason:
          'Widgets reach infrastructure, SharedPreferences, get_it and the '
          'audio packages only through an application provider or notifier.',
    );
    expect(
      _presentationBaseline.difference(found),
      isEmpty,
      reason: 'These baseline edges are gone: delete them from the baseline.',
    );
  });

  test('application imports no new infrastructure beyond the ports and '
      'telemetry', () {
    final found = edges
        .where((e) {
          if (_layerOf(e.from) != 'application') return false;
          if (_layerOf(e.to) != 'infrastructure') return false;
          return !_applicationMayUse.contains(e.to);
        })
        .map((e) => e.toString())
        .toSet();
    expect(
      found.difference(_applicationToInfrastructureBaseline),
      isEmpty,
      reason:
          'Application depends on the ports (i_*_service.dart, '
          'i_timer_engine.dart) and telemetry.dart, not on concrete '
          'infrastructure. Inject the implementation through a provider.',
    );
    expect(
      _applicationToInfrastructureBaseline.difference(found),
      isEmpty,
      reason: 'These baseline edges are gone: delete them from the baseline.',
    );
  });

  test('watch and Wear apps send nothing off the device', () {
    final manifest = File(
      'android/wear/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(
      manifest.contains('android.permission.INTERNET'),
      isFalse,
      reason: 'The Wear OS app has no network access. Telemetry is phone only.',
    );
    final telemetry = RegExp(
      r'^\s*import\s+(Sentry|Aptabase)',
      multiLine: true,
    );
    final offenders = Directory('ios/WODTimerWatch')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.swift'))
        .where((f) => telemetry.hasMatch(f.readAsStringSync()))
        .map((f) => f.path)
        .toList();
    expect(
      offenders,
      isEmpty,
      reason: 'The Apple Watch app sends nothing. Telemetry is phone only.',
    );
  });
}
