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

// تسجيل الصوت لمحادثة رفيق (lib/speech_bridge_web.dart): يُسجَّل ثم يُحوَّل WAV أحادي 16kHz،
// ويُرسل لدالة rafeeq فيكتبه Gemini نصاً. الصوت لا يُحفظ في أي مكان.
(function () {
  let rec = null, stream = null, chunks = [], timer = null, done = null, result = Promise.resolve('');
  const MAX_MS = 45000;

  function wav(samples, rate) {
    const buf = new ArrayBuffer(44 + samples.length * 2);
    const v = new DataView(buf);
    const w = (o, s) => { for (let i = 0; i < s.length; i++) v.setUint8(o + i, s.charCodeAt(i)); };
    w(0, 'RIFF'); v.setUint32(4, 36 + samples.length * 2, true); w(8, 'WAVE'); w(12, 'fmt ');
    v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, 1, true);
    v.setUint32(24, rate, true); v.setUint32(28, rate * 2, true); v.setUint16(32, 2, true); v.setUint16(34, 16, true);
    w(36, 'data'); v.setUint32(40, samples.length * 2, true);
    for (let i = 0; i < samples.length; i++) {
      const x = Math.max(-1, Math.min(1, samples[i]));
      v.setInt16(44 + i * 2, x < 0 ? x * 0x8000 : x * 0x7fff, true);
    }
    return new Uint8Array(buf);
  }

  async function toWavBase64(blob) {
    const Ctx = window.AudioContext || window.webkitAudioContext;
    const ctx = new Ctx();
    const decoded = await ctx.decodeAudioData(await blob.arrayBuffer());
    ctx.close && ctx.close();
    const rate = 16000;
    const off = new OfflineAudioContext(1, Math.max(1, Math.ceil(decoded.duration * rate)), rate);
    const src = off.createBufferSource();
    src.buffer = decoded; src.connect(off.destination); src.start();
    const out = await off.startRendering();
    const bytes = wav(out.getChannelData(0), rate);
    let bin = '';
    for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
    return btoa(bin);
  }

  window.rafeeqRec = {
    supported: function () {
      return !!(navigator.mediaDevices && navigator.mediaDevices.getUserMedia && window.MediaRecorder &&
        (window.AudioContext || window.webkitAudioContext) && window.OfflineAudioContext);
    },
    // يرجع '' عند البدء، أو سبب الفشل (denied / error)
    start: async function () {
      try {
        stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      } catch (e) {
        return (e && e.name === 'NotAllowedError') ? 'denied' : 'error';
      }
      chunks = [];
      try { rec = new MediaRecorder(stream); } catch (_) { stream.getTracks().forEach((t) => t.stop()); return 'error'; }
      result = new Promise((r) => { done = r; });
      rec.ondataavailable = (e) => { if (e.data && e.data.size) chunks.push(e.data); };
      rec.onstop = async () => {
        stream.getTracks().forEach((t) => t.stop());
        clearTimeout(timer);
        const blob = new Blob(chunks, { type: rec.mimeType || 'audio/webm' });
        let res = '';
        try { res = blob.size ? await toWavBase64(blob) : ''; } catch (_) { res = ''; }
        rec = null;
        if (done) { const d = done; done = null; d(res); }
      };
      rec.start();
      timer = setTimeout(() => { if (rec && rec.state === 'recording') rec.stop(); }, MAX_MS);
      return '';
    },
    // يوقف التسجيل (إن لم يتوقف وحده بعد ٤٥ ثانية) ويرجع الصوت WAV بصيغة base64 ('' إذا فشل)
    stop: function () {
      if (rec && rec.state === 'recording') rec.stop();
      return result;
    },
    // ينتظر انتهاء التسجيل (بالضغط أو بعد ٤٥ ثانية)
    wait: function () { return result; },
  };
})();

// بوصلة القبلة في المتصفح (lib/compass_bridge_web.dart).
// آيفون: يحتاج إذناً من ضغطة المستخدم، ويعطي webkitCompassHeading. أندرويد: deviceorientationabsolute (alpha).
(function () {
  let handler = null, evName = null;
  window.rafeeqCompass = {
    needsPermission: function () {
      return typeof DeviceOrientationEvent !== 'undefined' && typeof DeviceOrientationEvent.requestPermission === 'function';
    },
    // يُستدعى من الضغطة مباشرة. يرجع granted أو denied
    request: function () {
      if (!this.needsPermission()) return Promise.resolve('granted');
      return DeviceOrientationEvent.requestPermission().then((r) => r, () => 'denied');
    },
    // onHeading(درجات من الشمال باتجاه عقارب الساعة)
    start: function (onHeading) {
      this.stop();
      handler = function (e) {
        let h = null;
        if (typeof e.webkitCompassHeading === 'number' && !isNaN(e.webkitCompassHeading)) h = e.webkitCompassHeading;
        else if ((e.absolute || evName === 'deviceorientationabsolute') && typeof e.alpha === 'number') h = (360 - e.alpha) % 360;
        if (h === null) return;
        const so = (screen.orientation && typeof screen.orientation.angle === 'number') ? screen.orientation.angle : (window.orientation || 0);
        onHeading(((h + so) % 360 + 360) % 360);
      };
      evName = ('ondeviceorientationabsolute' in window) ? 'deviceorientationabsolute' : 'deviceorientation';
      window.addEventListener(evName, handler, true);
    },
    stop: function () {
      if (handler && evName) window.removeEventListener(evName, handler, true);
      handler = null;
    },
  };
})();

// حفظ صورة المشاركة على الجهاز (تنزيل) في الويب (lib/share_card.dart).
window.rafeeqDownload = function (b64, name) {
  try {
    const bin = atob(b64), bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    const url = URL.createObjectURL(new Blob([bytes], { type: 'image/png' }));
    const a = document.createElement('a');
    a.href = url; a.download = name; document.body.appendChild(a); a.click(); a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 4000);
    return true;
  } catch (_) { return false; }
};
