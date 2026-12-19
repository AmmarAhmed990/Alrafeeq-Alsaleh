// واجهة إشعارات الويب لتطبيق Flutter (lib/web_push_web.dart).
(function () {
  function b64ToBytes(s) {
    const pad = '='.repeat((4 - (s.length % 4)) % 4);
    const raw = atob((s + pad).replace(/-/g, '+').replace(/_/g, '/'));
    const out = new Uint8Array(raw.length);
    for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
    return out;
  }
  const isIOS = () => /iPhone|iPad|iPod/.test(navigator.userAgent) ||
    (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  const standalone = () => window.navigator.standalone === true ||
    window.matchMedia('(display-mode: standalone)').matches;
  const supported = () => 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;

  async function existing() {
    if (!supported()) return null;
    const reg = await navigator.serviceWorker.getRegistration('/');
    return reg ? await reg.pushManager.getSubscription() : null;
  }

  window.rafeeqPush = {
    // ios-install: آيفون من سفاري (يحتاج إضافة للشاشة الرئيسية)، unsupported، denied، on، off
    state: async function () {
      if (!supported()) return isIOS() && !standalone() ? 'ios-install' : 'unsupported';
      if (Notification.permission === 'denied') return 'denied';
      try { return (await existing()) && Notification.permission === 'granted' ? 'on' : 'off'; }
      catch (_) { return 'off'; }
    },
    // يُستدعى مباشرة من ضغطة المستخدم (شرط سفاري). يرجع JSON الاشتراك أو '' عند الرفض.
    enable: function (vapid) {
      const perm = Notification.requestPermission();
      return perm.then(async function (p) {
        if (p !== 'granted') return '';
        const reg = await navigator.serviceWorker.register('/push-sw.js', { scope: '/' });
        await navigator.serviceWorker.ready;
        let sub = await reg.pushManager.getSubscription();
        if (!sub) sub = await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: b64ToBytes(vapid) });
        return JSON.stringify(sub.toJSON());
      });
    },
    current: async function () {
      try { const s = await existing(); return s && Notification.permission === 'granted' ? JSON.stringify(s.toJSON()) : ''; }
      catch (_) { return ''; }
    },
    disable: async function () {
      try { const s = await existing(); if (!s) return ''; const ep = s.endpoint; await s.unsubscribe(); return ep; }
      catch (_) { return ''; }
    },
  };
})();

// تحويل الكلام إلى نص لمحادثة رفيق (lib/speech_bridge_web.dart). مجاني: خدمة المتصفح نفسه.
(function () {
  let rec = null;
  window.rafeeqSpeech = {
    supported: function () { return !!(window.SpeechRecognition || window.webkitSpeechRecognition); },
    // onText(نص حتى الآن)، onEnd(خطأ أو '')
    start: function (lang, onText, onEnd) {
      const R = window.SpeechRecognition || window.webkitSpeechRecognition;
      if (!R) { onEnd('unsupported'); return; }
      try { if (rec) rec.abort(); } catch (_) {}
      rec = new R();
      rec.lang = lang;
      rec.interimResults = true;
      rec.continuous = false;
      let failed = '';
      rec.onresult = function (e) {
        let t = '';
        for (let i = 0; i < e.results.length; i++) t += e.results[i][0].transcript;
        onText(t);
      };
      rec.onerror = function (e) { failed = e.error || 'error'; };
      rec.onend = function () { rec = null; onEnd(failed); };
      try { rec.start(); } catch (err) { rec = null; onEnd('error'); }
    },
    stop: function () { try { if (rec) rec.stop(); } catch (_) {} },
  };
})();
