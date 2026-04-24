// Reads an LCOV file and asserts that line coverage on a list of
// source-path prefixes meets a threshold.
//
// Usage:
//   dart run .github/scripts/check_coverage.dart <lcov-file> <threshold> <prefix>...
//
// Exits 0 on pass, 1 on any prefix below the threshold.

import 'dart:io';

void main(List<String> args) {
  if (args.length < 3) {
    stderr.writeln(
      'usage: check_coverage <lcov-file> <threshold> <prefix>...',
    );
    exit(2);
  }
  final lcovPath = args[0];
  final threshold = double.parse(args[1]);
  final prefixes = args.sublist(2);

  final lines = File(lcovPath).readAsLinesSync();

  final found = <int, _FileCoverage>{};
  String? currentFile;
  var currentLines = 0;
  var currentHits = 0;

  void flush() {
    if (currentFile != null) {
      found[found.length] =
          _FileCoverage(currentFile!, currentLines, currentHits);
    }
    currentFile = null;
    currentLines = 0;
    currentHits = 0;
  }

  for (final raw in lines) {
    if (raw.startsWith('SF:')) {
      currentFile = raw.substring(3).replaceAll(r'\', '/');
    } else if (raw.startsWith('DA:')) {
      final parts = raw.substring(3).split(',');
      currentLines += 1;
      if (int.parse(parts[1]) > 0) currentHits += 1;
    } else if (raw.startsWith('end_of_record')) {
      flush();
    }
  }
  flush();

  var pass = true;
  for (final prefix in prefixes) {
    var totalLines = 0;
    var totalHits = 0;
    for (final entry in found.values) {
      if (entry.file.contains(prefix)) {
        totalLines += entry.lines;
        totalHits += entry.hits;
      }
    }
    if (totalLines == 0) {
      stderr.writeln('NO COVERAGE DATA matched prefix "$prefix"');
      pass = false;
      continue;
    }
    final pct = totalHits * 100.0 / totalLines;
    final ok = pct >= threshold;
    stdout.writeln(
      '${ok ? 'PASS' : 'FAIL'}  $prefix  '
      '${pct.toStringAsFixed(2)}%  ($totalHits / $totalLines lines, '
      'threshold ${threshold.toStringAsFixed(1)}%)',
    );
    if (!ok) pass = false;
  }
  exit(pass ? 0 : 1);
}

class _FileCoverage {
  _FileCoverage(this.file, this.lines, this.hits);
  final String file;
  final int lines;
  final int hits;
}
