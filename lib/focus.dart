import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';

/// وضع التركيز: على أندرويد يفعّل «عدم الإزعاج» (يمرّ المنبه فقط) ويبقي الشاشة مضاءة،
/// ويخفي أشرطة النظام. على الويب يكتفي بإخفاء ما يشتت داخل التطبيق.
class FocusMode {
  static const _ch = MethodChannel('alrafeeq/focus');

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// هل سمح المستخدم للتطبيق بالتحكم في «عدم الإزعاج»؟
  static Future<bool> hasAccess() async {
    if (!supported) return false;
    try {
      return await _ch.invokeMethod<bool>('hasAccess') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openSettings() async {
    if (!supported) return;
    try {
      await _ch.invokeMethod('openSettings');
    } catch (_) {}
  }

  /// يرجع true إذا تفعّل كتم الإشعارات فعلاً.
  static Future<bool> enable() async {
    if (supported) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      try {
        return await _ch.invokeMethod<bool>('enable') ?? false;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  static Future<void> disable() async {
    if (supported) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      try {
        await _ch.invokeMethod('disable');
      } catch (_) {}
    }
  }
}
