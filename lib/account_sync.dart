import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'appearance.dart';
import 'notifier.dart';
import 'daily_tasks.dart';
import 'my_groups.dart';
import 'i18n.dart';

/// ما يُحفظ في حساب المستخدم على Supabase (جدول profiles).
const _syncKeys = [
  'name', 'pw_ppd', 'pw_start', 'pw_done', 'pw_page', 'pw_today', 'daily_tasks', 'daily_tasks_day', 'tasks', 'qfont', 'lastpage', 'last', 'groups',
  'n_wird_on', 'n_wird_h', 'n_wird_m', 'n_mulk_on', 'n_mulk_h', 'n_mulk_m',
  'n_am_on', 'n_am_h', 'n_am_m', 'n_pm_on', 'n_pm_h', 'n_pm_m', 'n_sunnah_on', // اللغة والمظهر لا يُزامَنان: يبقيان على الجهاز (lang/theme)
  'n_witr_on', 'n_witr_h', 'n_witr_m', 'n_hq_on', 'n_hq_every',
  'pages_log', 'ad_done_morning', 'ad_done_evening', 'ad_done_sleep',
  'n_tasks_on', 'n_pt_on', 'n_adua_on', // الموقع نفسه لا يُرفع: يبقى على الجهاز
  'bookmarks', 'events', 'goals', 'goal_khatmas', 'quiz_done', 'quiz_right',
];
const _doubleKeys = {'qfont'};

/// رابط الرجوع للتطبيق بعد تسجيل الدخول بـ Google.
const mobileRedirect = 'alrafeeq://login-callback';

/// يزيد كلما تغيّرت البيانات أو الحساب، لتعيد الشاشات بناء نفسها.
final ValueNotifier<int> accountTick = ValueNotifier(0);

class AccountSync {
  static SupabaseClient get _sb => Supabase.instance.client;
  static SharedPreferences? _p;
  static Timer? _timer;
  static String _lastPushed = '';
  static StreamSubscription<AuthState>? _sub;

  /// آخر خطأ من تسجيل الدخول عبر المتصفح (يعرضه حسابي).
  static final ValueNotifier<String?> authError = ValueNotifier(null);

  static User? get user => _sb.auth.currentUser;
  static bool get signedIn => user != null && !user!.isAnonymous;

  static String get identityLabel {
    final u = user;
    if (u == null) return '';
    if ((u.email ?? '').isNotEmpty) return u.email!;
    if ((u.phone ?? '').isNotEmpty) return '+${u.phone}';
    return '';
  }

  static String get redirect {
    if (!kIsWeb) return mobileRedirect;
    final b = Uri.base;
    return Uri(scheme: b.scheme, host: b.host, port: b.hasPort ? b.port : null, path: b.path)
        .toString();
  }

  static bool _started = false;

  static void start(SharedPreferences p) {
    _p = p;
    if (_started) return; // يُستدعى من Root (شاشة الدخول) ومن HomeShell: مرة واحدة تكفي
    _started = true;
    _sub ??= _sb.auth.onAuthStateChange.listen((s) async {
      if ((s.event == AuthChangeEvent.signedIn || s.event == AuthChangeEvent.userUpdated) &&
          signedIn) {
        authError.value = null;
        await _guardAccountSwitch();
        await _p?.setBool('google_known', true); // هذا الجهاز دخل بحساب من قبل
        await pull();
      } else {
        await _rememberUser();
      }
      accountTick.value++;
    }, onError: (Object e) {
      if (!_fallbackIfAlreadyLinked('$e')) authError.value = '$e';
      accountTick.value++;
    });
    _timer ??= Timer.periodic(Duration(seconds: 20), (_) => push());
    if (signedIn) {
      _guardAccountSwitch().then((_) => pull());
    } else {
      _rememberUser();
    }
    // رجوع من Google برسالة خطأ «الحساب مربوط بمستخدم آخر»: ندخل على ذلك الحساب مباشرة
    if (kIsWeb) {
      _fallbackIfAlreadyLinked(Uri.base.toString());
    } else {
      try {
        final links = AppLinks();
        links.getInitialLink().then((u) {
          if (u != null) _fallbackIfAlreadyLinked(u.toString());
        });
        _linkSub ??= links.uriLinkStream.listen((u) => _fallbackIfAlreadyLinked(u.toString()));
      } catch (_) {}
    }
  }

  static StreamSubscription<Uri>? _linkSub;
  static DateTime? _lastFallback;

  /// ربط حساب Google يفشل إذا كان الحساب مسجّلاً من قبل (على جهاز آخر أو قبل تسجيل الخروج).
  /// وقتها ندخل على الحساب الموجود بدل الربط. يرجع true إذا تعامل مع الخطأ.
  static bool _fallbackIfAlreadyLinked(String raw) {
    String s;
    try {
      s = Uri.decodeFull(raw).toLowerCase();
    } catch (_) {
      s = raw.toLowerCase();
    }
    if (!(s.contains('identity_already_exists') || s.contains('already linked'))) return false;
    if (signedIn) return true;
    // نتصرف فقط إذا بدأ المستخدم الدخول بـ Google من هذا الجهاز، لا بسبب رابط من طرف آخر
    if (!(_p?.getBool(_pendingKey) ?? false)) return true;
    final now = DateTime.now();
    if (_lastFallback != null && now.difference(_lastFallback!).inSeconds < 60) return true;
    _lastFallback = now;
    if (_p?.getString(_providerKey) == 'apple') {
      apple(linkFirst: false);
    } else {
      google(linkFirst: false);
    }
    return true;
  }

  static const _pendingKey = 'oauth_pending';
  static const _providerKey = 'oauth_provider'; // google أو apple: آخر طريقة بدأ بها المستخدم الدخول
  static const _lastUidKey = 'last_uid';

  static Future<void> _rememberUser() async {
    final id = _sb.auth.currentUser?.id;
    if (id != null) await _p?.setString(_lastUidKey, id);
  }

  /// إذا تغيّر الحساب دون أن يبدأ المستخدم تسجيل الدخول من هذا الجهاز
  /// (مثلاً رابط من طرف آخر)، لا ننقل بيانات الجهاز إلى الحساب الجديد.
  static Future<void> _guardAccountSwitch() async {
    final p = _p;
    final id = _sb.auth.currentUser?.id;
    if (p == null || id == null) return;
    final last = p.getString(_lastUidKey);
    final pending = p.getBool(_pendingKey) ?? false;
    if (last != null && last != id && !pending) {
      for (final k in _syncKeys) {
        await p.remove(k);
      }
      await clearGroupCache(p);
      _lastPushed = '';
    }
    await p.setBool(_pendingKey, false);
    await p.setString(_lastUidKey, id);
  }

  static Map<String, Object?> _collect(SharedPreferences p) => {
        for (final k in _syncKeys)
          if (p.containsKey(k)) k: p.get(k),
      };

  static Future<void> _apply(SharedPreferences p, Map<String, dynamic> d) async {
    for (final k in _syncKeys) {
      final v = d[k];
      if (v == null) continue;
      if (_doubleKeys.contains(k) && v is num) {
        await p.setDouble(k, v.toDouble());
      } else if (v is bool) {
        await p.setBool(k, v);
      } else if (v is int) {
        await p.setInt(k, v);
      } else if (v is double) {
        await p.setDouble(k, v);
      } else if (v is String) {
        await p.setString(k, v);
      } else if (v is List) {
        await p.setStringList(k, [for (final x in v) '$x']);
      }
    }
  }

  /// يرفع البيانات المحلية للحساب (إذا تغيّرت).
  static Future<void> push({bool force = false}) async {
    final p = _p;
    if (p == null || !signedIn) return;
    await _saveGreetName(p);
    final data = _collect(p);
    final enc = jsonEncode(data);
    if (!force && enc == _lastPushed) return;
    try {
      await _sb.from('profiles').upsert({
        'user_id': user!.id,
        'data': data,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      _lastPushed = enc;
    } catch (_) {}
  }

  /// يجلب بيانات الحساب ويدمجها مع الموجود على الجهاز.
  static Future<void> pull() async {
    final p = _p;
    if (p == null || !signedIn) return;
    try {
      final row = await _sb.from('profiles').select('data').eq('user_id', user!.id).maybeSingle();
      if (row != null) {
        final remote = Map<String, dynamic>.from(row['data'] as Map);
        final local = _collect(p);
        final merged = <String, dynamic>{...local, ...remote};
        // أيام الإنجاز: نجمع الاثنين
        final days = <String>{
          ...((local['pw_done'] as List?) ?? []).map((e) => '$e'),
          ...((remote['pw_done'] as List?) ?? []).map((e) => '$e'),
        };
        if (days.isNotEmpty) merged['pw_done'] = days.toList()..sort();
        // المهام: نجمع حسب المعرّف
        merged['tasks'] = _mergeTasks(local['tasks'] as String?, remote['tasks'] as String?);
        if (merged['tasks'] == null) merged.remove('tasks');
        // الاسم من Google إذا ما عنده اسم
        if ((merged['name'] ?? '').toString().isEmpty) {
          final n = user?.userMetadata?['full_name'] ?? user?.userMetadata?['name'];
          if (n != null) merged['name'] = '$n';
        }
        await _apply(p, merged);
        await ensureDailyTasks(p); // المهام اليومية المتكررة لهذا الحساب
        appThemeMode.value = p.getString('theme') == 'dark' ? ThemeMode.dark : ThemeMode.light;
        await Notifier.apply(p);
      } else if ((p.getString('name') ?? '').isEmpty) {
        final n = user?.userMetadata?['full_name'] ?? user?.userMetadata?['name'];
        if (n != null) await p.setString('name', '$n');
      }
      await push(force: true);
      accountTick.value++;
    } catch (_) {}
  }

  static String? _mergeTasks(String? a, String? b) {
    List decode(String? s) {
      try {
        return s == null ? [] : jsonDecode(s) as List;
      } catch (_) {
        return [];
      }
    }

    final out = <dynamic>[];
    final seen = <String>{};
    for (final t in [...decode(b), ...decode(a)]) {
      final id = '${(t as Map)['id']}';
      if (seen.add(id)) out.add(t);
    }
    return out.isEmpty ? null : jsonEncode(out);
  }

  /// تسجيل الدخول بـ Google. الحساب الجديد يرتبط بنفس المستخدم الحالي
  /// فتبقى مجموعاته. إذا كان الحساب مستخدماً من قبل ندخل عليه مباشرة.
  static Future<void> google({bool linkFirst = true}) => _oauth(OAuthProvider.google, 'google', linkFirst);

  /// تسجيل الدخول بحساب Apple (شرط App Store لأن التطبيق فيه الدخول بـ Google).
  /// يحتاج تفعيل مزوّد Apple في Supabase (Authentication → Providers → Apple).
  static Future<void> apple({bool linkFirst = true}) => _oauth(OAuthProvider.apple, 'apple', linkFirst);

  static Future<void> _oauth(OAuthProvider provider, String name, bool linkFirst) async {
    authError.value = null;
    await _p?.setBool(_pendingKey, true); // المستخدم هو من بدأ الدخول
    await _p?.setString(_providerKey, name);
    final u = user;
    final known = _p?.getBool('google_known') ?? false;
    if (linkFirst && !known && u != null && u.isAnonymous) {
      try {
        await _sb.auth.linkIdentity(provider, redirectTo: redirect);
        return;
      } catch (_) {}
    }
    await _sb.auth.signInWithOAuth(provider, redirectTo: redirect);
  }

  /// يحذف الحساب وكل بياناته من الخادم، ثم يمسحها من الجهاز.
  static Future<void> deleteAccount() async {
    await _sb.rpc('delete_my_account');
    _lastPushed = 'deleted';
    await signOut(pushFirst: false);
  }

  /// الاسم الأول للتحية في شاشة التحميل (للمسجّلين فقط، لا يُزامن، ويُحذف عند الخروج).
  static Future<void> _saveGreetName(SharedPreferences p) async {
    final first = (p.getString('name') ?? '').trim().split(RegExp(r'\s+')).first;
    if (first.isEmpty) {
      await p.remove('greet_name');
    } else if (p.getString('greet_name') != first) {
      await p.setString('greet_name', first);
    }
  }

  /// تسجيل الخروج: نمسح البيانات المحفوظة من الجهاز ونرجع لمستخدم مجهول.
  static Future<void> signOut({bool pushFirst = true}) async {
    final p = _p;
    if (pushFirst) await push(force: true);
    try {
      await _sb.auth.signOut();
    } catch (_) {}
    if (p != null) {
      for (final k in _syncKeys) {
        await p.remove(k);
      }
      await clearGroupCache(p);
      await p.remove('greet_name');
    }
    _lastPushed = '';
    try {
      await _sb.auth.signInAnonymously();
    } catch (_) {}
    accountTick.value++;
  }
}
