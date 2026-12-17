// يرسل إشعارات الويب (Web Push) التي حان وقتها.
// يستدعيه pg_cron كل دقيقة مع الترويسة x-cron-secret. المفاتيح في Supabase Vault (vapid_keys، push_cron_secret).
import { createClient } from "jsr:@supabase/supabase-js@2";
import * as webpush from "jsr:@negrel/webpush@0.5";

const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

let server: webpush.ApplicationServer | null = null;
let cronSecret: string | null = null;

async function secret(name: string): Promise<string> {
  const { data, error } = await sb.rpc("push_secret", { p_name: name });
  if (error || !data) throw new Error(`missing secret ${name}`);
  return data as string;
}

async function appServer() {
  if (server) return server;
  const keys = await webpush.importVapidKeys(JSON.parse(await secret("vapid_keys")));
  server = await webpush.ApplicationServer.new({
    contactInformation: "https://alrafeeq-alsaleh.pages.dev",
    vapidKeys: keys,
  });
  return server;
}

Deno.serve(async (req) => {
  cronSecret ??= await secret("push_cron_secret");
  if (req.headers.get("x-cron-secret") !== cronSecret) return new Response("forbidden", { status: 403 });

  const { data, error } = await sb.rpc("take_due_pushes");
  if (error) return new Response(error.message, { status: 500 });
  const rows = (data ?? []) as { endpoint: string; p256dh: string; auth: string; title: string; body: string }[];
  if (rows.length === 0) return new Response("0");

  const srv = await appServer();
  let sent = 0;
  await Promise.all(rows.map(async (r) => {
    try {
      const sub = srv.subscribe({ endpoint: r.endpoint, keys: { p256dh: r.p256dh, auth: r.auth } });
      await sub.pushTextMessage(JSON.stringify({ title: r.title, body: r.body }), { ttl: 1800 });
      sent++;
    } catch (e) {
      // الاشتراك انتهى (ألغى المستخدم الإذن أو حذف التطبيق): نحذفه
      const status = e instanceof webpush.PushMessageError ? e.response.status : 0;
      if (status === 404 || status === 410) await sb.rpc("drop_push_sub", { p_endpoint: r.endpoint });
    }
  }));
  return new Response(String(sent));
});
