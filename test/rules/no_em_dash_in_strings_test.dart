import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// App copy never uses an em dash (U+2014). Comments are not checked.

const _emDash = '\u2014';

/// Strips // and /* */ comments from Dart source, keeping string literals
/// (single, double, triple-quoted and raw). Interpolations are treated as
/// part of the string, which is close enough for a character scan.
String _withoutComments(String src) {
  final out = StringBuffer();
  var i = 0;
  while (i < src.length) {
    if (src.startsWith('//', i)) {
      final end = src.indexOf('\n', i);
      i = end < 0 ? src.length : end;
      continue;
    }
    if (src.startsWith('/*', i)) {
      final close = src.indexOf('*/', i + 2);
      final end = close < 0 ? src.length : close + 2;
      // Keep the line count so reported line numbers stay right.
      out.write('\n' * '\n'.allMatches(src.substring(i, end)).length);
      i = end;
      continue;
    }
    final c = src[i];
    if (c == "'" || c == '"') {
      final raw = i > 0 && src[i - 1] == 'r';
      final triple = src.startsWith(c * 3, i);
      final quote = triple ? c * 3 : c;
      var j = i + quote.length;
      while (j < src.length && !src.startsWith(quote, j)) {
        if (!raw && src[j] == r'\') {
          j += 2;
          continue;
        }
        if (!triple && src[j] == '\n') break;
        j++;
      }
      final end = (j + quote.length).clamp(0, src.length);
      out.write(src.substring(i, end));
      i = end;
      continue;
    }
    out.write(c);
    i++;
  }
  return out.toString();
}

void main() {
  test('no em dash in string literals under lib/', () {
    final hits = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final file in files) {
      final code = _withoutComments(file.readAsStringSync());
      final lines = code.split('\n');
      for (var n = 0; n < lines.length; n++) {
        if (lines[n].contains(_emDash)) hits.add('${file.path}:${n + 1}');
      }
    }
    expect(
      hits,
      isEmpty,
      reason:
          'App copy uses no em dashes. Use a comma, a colon, a full stop or '
          'two short lines instead.',
    );
  });
}
