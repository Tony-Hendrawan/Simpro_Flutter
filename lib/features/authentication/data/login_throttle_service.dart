import 'package:shared_preferences/shared_preferences.dart';

class LoginThrottleStatus {
  final int failedInCycle;
  final int remainingAttempts;
  final int lockoutLevel;
  final Duration remainingLockDuration;

  const LoginThrottleStatus({
    required this.failedInCycle,
    required this.remainingAttempts,
    required this.lockoutLevel,
    required this.remainingLockDuration,
  });

  bool get isLocked => remainingLockDuration > Duration.zero;
}

/// Mengelola batas percobaan login gagal (maks 5x per siklus) dengan penundaan
/// bertahap (+5 menit setiap siklus 5x gagal: 5 menit -> 10 menit -> 15 menit...).
class LoginThrottleService {
  LoginThrottleService._();

  static const int maxAttemptsPerCycle = 5;
  static const int lockoutStepMinutes = 5;

  static const String _keyFailed = 'simpro_login_failed_count_v1';
  static const String _keyLevel = 'simpro_login_lockout_level_v1';
  static const String _keyLockedUntil = 'simpro_login_locked_until_ms_v1';

  static Future<LoginThrottleStatus> getStatus() async {
    final prefs = await SharedPreferences.getInstance();
    var failed = prefs.getInt(_keyFailed) ?? 0;
    final level = prefs.getInt(_keyLevel) ?? 0;
    var lockedUntilMs = prefs.getInt(_keyLockedUntil) ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    if (lockedUntilMs > 0 && nowMs >= lockedUntilMs) {
      lockedUntilMs = 0;
      failed = 0;
      await prefs.setInt(_keyLockedUntil, 0);
      await prefs.setInt(_keyFailed, 0);
    }

    final remainingMs = lockedUntilMs > nowMs ? lockedUntilMs - nowMs : 0;
    return LoginThrottleStatus(
      failedInCycle: failed,
      remainingAttempts: (maxAttemptsPerCycle - failed).clamp(0, maxAttemptsPerCycle),
      lockoutLevel: level,
      remainingLockDuration: Duration(milliseconds: remainingMs),
    );
  }

  static Future<LoginThrottleStatus> recordFailure() async {
    final prefs = await SharedPreferences.getInstance();
    final current = await getStatus();
    if (current.isLocked) return current;

    var failed = current.failedInCycle + 1;
    var level = current.lockoutLevel;
    var lockedUntilMs = 0;

    if (failed >= maxAttemptsPerCycle) {
      level += 1;
      final waitMinutes = level * lockoutStepMinutes;
      lockedUntilMs = DateTime.now().millisecondsSinceEpoch + waitMinutes * 60 * 1000;
      failed = 0;
      await prefs.setInt(_keyLevel, level);
      await prefs.setInt(_keyLockedUntil, lockedUntilMs);
      await prefs.setInt(_keyFailed, 0);

      return LoginThrottleStatus(
        failedInCycle: 0,
        remainingAttempts: 0,
        lockoutLevel: level,
        remainingLockDuration: Duration(minutes: waitMinutes),
      );
    }

    await prefs.setInt(_keyFailed, failed);
    return LoginThrottleStatus(
      failedInCycle: failed,
      remainingAttempts: maxAttemptsPerCycle - failed,
      lockoutLevel: level,
      remainingLockDuration: Duration.zero,
    );
  }

  static Future<void> resetOnSuccess() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyFailed);
    await prefs.remove(_keyLevel);
    await prefs.remove(_keyLockedUntil);
  }
}
