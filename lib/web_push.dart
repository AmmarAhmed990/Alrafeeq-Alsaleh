import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'web_push_bridge_stub.dart' if (dart.library.js_interop) 'web_push_bridge_web.dart';

/// إشعارات الويب (Web Push): للموقع، وخصوصاً الآيفون بعد «إضافة إلى الشاشة الرئيسية» (iOS 16.4+).
/// الجهاز يحسب مواعيد تذكيراته ويرفعها (set_push_queue)، والخادم يرسلها في وقتها
/// (دالة push-send يستدعيها pg_cron كل دقيقة).
class WebPush {
  /// on / off / denied / ios-install / unsupported
  static final state = ValueNotifier<String>('unsupported');

  static SupabaseClient get _sb => Supabase.instance.client;

  static Future<String> refresh() async {
    state.value = await bridgeState();
    return state.value;
  }

  static Future<bool> _save(String json) async {
    if (json.isEmpty || _sb.auth.currentUser == null) return false;
    final s = jsonDecode(json) as Map<String, dynamic>;
    final keys = (s['keys'] as Map?) ?? const {};
    await _sb.rpc('save_push_sub', params: {
      'p_endpoint': s['endpoint'],
      'p_p256dh': keys['p256dh'],
      'p_auth': keys['auth'],
    });
    return true;
  }

  /// يُستدعى من ضغطة المستخدم مباشرة (أول سطر، بلا await قبله).
  static Future<bool> enable() async {
    final json = await bridgeEnable(vapidPublicKey);
    var ok = false;
    try {
      ok = await _save(json);
    } catch (_) {}
    await refresh();
    return ok;
  }

  static Future<void> disable() async {
    final ep = await bridgeDisable();
    try {
      if (ep.isNotEmpty) await _sb.rpc('remove_push_sub', params: {'p_endpoint': ep});
    } catch (_) {}
    await refresh();
  }

  /// يرفع جدول التذكيرات القادمة إن كانت الإشعارات مفعّلة على هذا الجهاز.
  static Future<void> sync(List<Map<String, String>> items) async {
    try {
      final json = await bridgeCurrent();
      if (!await _save(json)) return;
      items.sort((a, b) => a['at']!.compareTo(b['at']!));
      await _sb.rpc('set_push_queue', params: {'items': items.take(400).toList()});
    } catch (_) {}
  }
}
