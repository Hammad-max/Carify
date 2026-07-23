import 'package:shared_preferences/shared_preferences.dart';

/// Cross-platform key/value store backed by SharedPreferencesAsync (the
/// modern API that's properly registered on web) with an in-memory cache so
/// the public read API stays synchronous (every existing call site uses
/// `readString` synchronously).
///
/// Call [init] once after registering the service in the locator and before
/// running the app, so the cache is hot when widgets first build. Any
/// platform-channel failure is swallowed and the service falls back to a
/// session-only in-memory cache so the rest of the app still works.
class ShareprefsService {
  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  final Map<String, String> _cache = <String, String>{};

  /// Preload all existing string preferences into the in-memory cache.
  /// Never throws — on platform-channel errors we fall back to in-memory.
  Future<void> init() async {
    try {
      final Set<String> keys = await _prefs.getKeys();
      for (final String key in keys) {
        try {
          final String? value = await _prefs.getString(key);
          if (value != null) _cache[key] = value;
        } catch (_) {
          // Skip keys that error individually rather than aborting init.
        }
      }
    } catch (_) {
      // SharedPreferencesAsync not available on this platform; the in-memory
      // cache below still services reads/writes for this session.
    }
  }

  bool contains(String key) => _cache.containsKey(key);

  /// Remove a key. Fire-and-forget on the disk write; the in-memory cache is
  /// updated synchronously so subsequent [readString]s see the change.
  void remove(String key) {
    _cache.remove(key);
    _prefs.remove(key).catchError((_) {});
  }

  /// Persist a string. The in-memory cache is updated synchronously so callers
  /// that read immediately afterwards observe the new value without awaiting.
  void setString(String key, String value) {
    _cache[key] = value;
    _prefs.setString(key, value).catchError((_) {});
  }

  /// Returns the cached string, or empty string when the key is missing.
  String readString(String key) => _cache[key] ?? '';
}
