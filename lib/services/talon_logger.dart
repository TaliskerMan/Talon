// Change Comment (2026-12-06, v1.0.17, CP-Logging / CP-ChangeComments / CP-Comments):
// Added owner-only local diagnostic logging for Talon so card-theme discovery,
// extraction, and runtime errors are recorded cleanly for troubleshooting.

import 'dart:io';

/// Lightweight, owner-only local diagnostic logger for Talon.
///
/// Writes timestamped operational messages to `~/.local/share/talon/logs/talon.log`
/// (honoring `XDG_DATA_HOME`) with automatic 1 MiB rotation so failures such as
/// card-theme extraction errors are never silently lost.
///
/// Copyright (c) 2026 Chuck Talk (chuck@nordheim.online).
/// Distributed under the GNU General Public License v3.0 (GPL-3.0-or-later).
class TalonLogger {
  TalonLogger._();

  static const int _maxLogBytes = 1024 * 1024;

  /// Resolves the active diagnostic log file path on the current platform.
  static String get logFilePath {
    final home = Platform.environment['HOME'];
    final xdgDataHome = Platform.environment['XDG_DATA_HOME'];
    final baseDir = (xdgDataHome != null && xdgDataHome.isNotEmpty)
        ? xdgDataHome
        : (home != null && home.isNotEmpty
            ? '$home/.local/share'
            : Directory.systemTemp.path);
    return '$baseDir/talon/logs/talon.log';
  }

  /// Records an informational operational message to the local log file.
  static void info(String message) => _write('INFO', message);

  /// Records a warning message to the local log file.
  static void warn(String message) => _write('WARN', message);

  /// Records an error message to the local log file.
  static void error(String message) => _write('ERROR', message);

  /// Appends a formatted log entry, enforcing directory creation, rotation,
  /// and best-effort owner-only file permissions without throwing into callers.
  static void _write(String level, String message) {
    try {
      final file = File(logFilePath);
      final dir = file.parent;
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
        _restrictPosixMode(dir.path, '700');
      }
      if (file.existsSync() && file.lengthSync() >= _maxLogBytes) {
        final backup = File('$logFilePath.1');
        if (backup.existsSync()) {
          backup.deleteSync();
        }
        file.renameSync(backup.path);
      }
      final timestamp = DateTime.now().toUtc().toIso8601String();
      file.writeAsStringSync(
        '$timestamp [$level] $message\n',
        mode: FileMode.append,
        flush: true,
      );
      _restrictPosixMode(file.path, '600');
    } on FileSystemException {
      // Logging must never crash gameplay if the host filesystem is read-only.
    }
  }

  /// Applies restrictive POSIX permissions (`0700` dir / `0600` file) on Linux/macOS.
  static void _restrictPosixMode(String path, String mode) {
    if (!Platform.isLinux && !Platform.isMacOS) return;
    try {
      Process.runSync('chmod', [mode, path]);
    } on ProcessException {
      // Ignore if chmod is unavailable in restricted test sandboxes.
    }
  }
}
