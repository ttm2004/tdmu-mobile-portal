import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Cache service — lưu dữ liệu API xuống local để xem offline.
/// Mỗi key có TTL (time-to-live). Hết TTL thì vẫn trả về data cũ
/// nhưng đánh dấu [isStale] = true để UI biết cần refresh.
class CacheService {
  CacheService._();
  static final CacheService instance = CacheService._();

  static const _prefix = 'tdmu_cache_';
  static const _tsMeta = 'tdmu_cache_ts_';

  // TTL mặc định cho từng loại dữ liệu
  static const Duration ttlTimetable   = Duration(hours: 6);
  static const Duration ttlGrades      = Duration(hours: 2);
  static const Duration ttlExamSchedule = Duration(hours: 4);
  static const Duration ttlSubjects    = Duration(hours: 2);

  // ── Keys ────────────────────────────────────────────────────
  static const keyTimetable    = 'timetable';
  static const keyGrades       = 'grades';
  static const keyExamSchedule = 'exam_schedule';
  static const keySubjects     = 'subjects';

  // ── Write ────────────────────────────────────────────────────
  Future<void> set(String key, dynamic data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_prefix$key', jsonEncode(data));
    await prefs.setInt('$_tsMeta$key', DateTime.now().millisecondsSinceEpoch);
  }

  // ── Read ─────────────────────────────────────────────────────
  Future<CacheResult<T>?> get<T>(String key, Duration ttl) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_prefix$key');
    if (raw == null) return null;

    final ts = prefs.getInt('$_tsMeta$key') ?? 0;
    final age = DateTime.now().millisecondsSinceEpoch - ts;
    final isStale = age > ttl.inMilliseconds;

    final data = jsonDecode(raw) as T;
    return CacheResult(data: data, isStale: isStale, cachedAt: DateTime.fromMillisecondsSinceEpoch(ts));
  }

  // ── Clear ────────────────────────────────────────────────────
  Future<void> clear(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_prefix$key');
    await prefs.remove('$_tsMeta$key');
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((k) => k.startsWith(_prefix) || k.startsWith(_tsMeta));
    for (final k in keys) await prefs.remove(k);
  }
}

class CacheResult<T> {
  const CacheResult({
    required this.data,
    required this.isStale,
    required this.cachedAt,
  });
  final T data;
  final bool isStale;       // true = hết TTL, nên refresh
  final DateTime cachedAt;

  String get cachedAtLabel {
    final diff = DateTime.now().difference(cachedAt);
    if (diff.inMinutes < 1) return 'vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    return '${diff.inDays} ngày trước';
  }
}
