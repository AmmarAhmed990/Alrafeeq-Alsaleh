-- الرفيق الصالح — Supabase schema
-- Run once: Supabase dashboard -> SQL Editor -> New query -> paste -> Run.
-- Before using the app: Authentication -> Providers -> turn on "Anonymous Sign-Ins".

create table if not exists public.groups (
  code          text primary key check (code ~ '^[a-z0-9]{6,20}$'),
  name          text not null default 'ختمة القروب' check (char_length(name) <= 40),
  pages_per_day int  not null check (pages_per_day between 1 and 604),
  start_date    date not null,
  total_pages   int  not null default 604,
  owner_id      uuid not null default auth.uid(),
  created_at    timestamptz not null default now()
);

create table if not exists public.members (
  group_code text not null references public.groups(code) on delete cascade,
  user_id    uuid not null,
  name       text not null check (char_length(name) between 1 and 24),
  joined_at  timestamptz not null default now(),
  primary key (group_code, user_id)
);

-- One row per finished day (delete the row to undo).
create table if not exists public.completions (
  group_code text not null references public.groups(code) on delete cascade,
  user_id    uuid not null,
  day        date not null,
  primary key (group_code, user_id, day)
);

-- People the host approved.
create table if not exists public.allowed (
  group_code text not null references public.groups(code) on delete cascade,
  user_id    uuid not null,
  name       text not null,
  primary key (group_code, user_id)
);

-- Join requests waiting for the host.
create table if not exists public.requests (
  group_code text not null references public.groups(code) on delete cascade,
  user_id    uuid not null,
  name       text not null check (char_length(name) between 1 and 24),
  created_at timestamptz not null default now(),
  primary key (group_code, user_id)
);

create table if not exists public.nudges (
  group_code text not null references public.groups(code) on delete cascade,
  from_id    uuid not null,
  to_id      uuid not null,
  day        date not null,
  primary key (group_code, from_id, to_id, day)
);

create index if not exists members_user_idx on public.members(user_id);

-- ---------- helper functions (security definer avoids policy recursion) ----------
create or replace function public.is_host(gcode text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.groups g where g.code = gcode and g.owner_id = auth.uid());
$$;

create or replace function public.is_member(gcode text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members m where m.group_code = gcode and m.user_id = auth.uid());
$$;

create or replace function public.is_allowed(gcode text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.allowed a where a.group_code = gcode and a.user_id = auth.uid());
$$;
revoke execute on function public.is_member(text), public.is_host(text), public.is_allowed(text) from public, anon;
grant execute on function public.is_member(text), public.is_host(text), public.is_allowed(text) to authenticated;

-- Lets someone with a code see the group's name before they are a member.
-- Groups cannot be listed; the code is the secret.
create or replace function public.group_preview(gcode text)
returns table (name text, pages_per_day int, start_date date)
language sql stable security definer set search_path = public as $$
  select g.name, g.pages_per_day, g.start_date from public.groups g where g.code = gcode;
$$;

revoke all on function public.group_preview(text) from public, anon;
grant execute on function public.group_preview(text) to authenticated;

-- ---------- row level security ----------
alter table public.groups      enable row level security;
alter table public.members     enable row level security;
alter table public.completions enable row level security;
alter table public.allowed     enable row level security;
alter table public.requests    enable row level security;
alter table public.nudges      enable row level security;

-- groups: members and the host read; only the host edits.
drop policy if exists groups_select on public.groups;
create policy groups_select on public.groups for select to authenticated
  using (owner_id = auth.uid() or public.is_member(code));
drop policy if exists groups_insert on public.groups;
create policy groups_insert on public.groups for insert to authenticated
  with check (owner_id = auth.uid());
drop policy if exists groups_update on public.groups;
create policy groups_update on public.groups for update to authenticated
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- members: members read; you add yourself only if approved (or you are the host);
-- you can rename yourself (name only; group_code cannot move you into another group); the host removes.
drop policy if exists members_select on public.members;
create policy members_select on public.members for select to authenticated
  using (public.is_member(group_code) or public.is_host(group_code));
drop policy if exists members_insert on public.members;
create policy members_insert on public.members for insert to authenticated
  with check (user_id = auth.uid() and (public.is_host(group_code) or public.is_allowed(group_code)));
drop policy if exists members_update on public.members;
create policy members_update on public.members for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid() and (public.is_host(group_code) or public.is_allowed(group_code)));
revoke update on public.members from anon, authenticated;
grant update (name) on public.members to authenticated;
drop policy if exists members_delete on public.members;
create policy members_delete on public.members for delete to authenticated
  using (user_id = auth.uid() or public.is_host(group_code));

-- completions: members read; you mark only yourself; the host can clean up removed members.
drop policy if exists completions_select on public.completions;
create policy completions_select on public.completions for select to authenticated
  using (public.is_member(group_code));
drop policy if exists completions_insert on public.completions;
create policy completions_insert on public.completions for insert to authenticated
  with check (user_id = auth.uid() and public.is_member(group_code));
drop policy if exists completions_delete on public.completions;
create policy completions_delete on public.completions for delete to authenticated
  using ((user_id = auth.uid() and public.is_member(group_code)) or public.is_host(group_code));

-- allowed: you see your own approval; the host manages all.
drop policy if exists allowed_select on public.allowed;
create policy allowed_select on public.allowed for select to authenticated
  using (user_id = auth.uid() or public.is_host(group_code));
drop policy if exists allowed_insert on public.allowed;
create policy allowed_insert on public.allowed for insert to authenticated
  with check (public.is_host(group_code));
drop policy if exists allowed_delete on public.allowed;
create policy allowed_delete on public.allowed for delete to authenticated
  using (user_id = auth.uid() or public.is_host(group_code));

-- requests: you send and cancel your own; the host reads and clears them.
drop policy if exists requests_select on public.requests;
create policy requests_select on public.requests for select to authenticated
  using (user_id = auth.uid() or public.is_host(group_code));
drop policy if exists requests_insert on public.requests;
create policy requests_insert on public.requests for insert to authenticated
  with check (user_id = auth.uid());
drop policy if exists requests_update on public.requests;
create policy requests_update on public.requests for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists requests_delete on public.requests;
create policy requests_delete on public.requests for delete to authenticated
  using (user_id = auth.uid() or public.is_host(group_code));

-- nudges: members read; you send only as yourself.
drop policy if exists nudges_select on public.nudges;
create policy nudges_select on public.nudges for select to authenticated
  using (public.is_member(group_code));
drop policy if exists nudges_insert on public.nudges;
create policy nudges_insert on public.nudges for insert to authenticated
  with check (from_id = auth.uid() and public.is_member(group_code));

-- ---------- live updates ----------
-- لا ننشر جداول المجموعات في postgres_changes: أحداث الحذف فيه لا تمر على RLS وتكشف رمز المجموعة.
-- بدلاً منها: كل تغيير يبث إشارة «تغيّر شيء» على قناة خاصة group:<code>، ولا يسمعها إلا من له علاقة بالمجموعة.
do $$
declare t text;
begin
  foreach t in array array['groups','members','completions','allowed','requests','nudges'] loop
    if exists (select 1 from pg_publication_tables
               where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime drop table public.%I', t);
    end if;
  end loop;
end $$;

create or replace function public.broadcast_group_change() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  r jsonb := to_jsonb(coalesce(new, old));
  code text := coalesce(r->>'group_code', r->>'code');
begin
  if code is not null then
    perform realtime.send(jsonb_build_object('table', tg_table_name, 'op', tg_op), 'change', 'group:' || code, true);
  end if;
  return null;
end $$;
revoke all on function public.broadcast_group_change() from public, anon, authenticated;

do $$
declare t text;
begin
  foreach t in array array['groups','members','completions','allowed','requests','nudges'] loop
    execute format('drop trigger if exists bc_%1$s on public.%1$s', t);
    execute format('create trigger bc_%1$s after insert or update or delete on public.%1$s for each row execute function public.broadcast_group_change()', t);
  end loop;
end $$;

drop policy if exists "group topic listen" on realtime.messages;
create policy "group topic listen" on realtime.messages for select to authenticated
  using (
    realtime.topic() like 'group:%' and (
      public.is_member(substr(realtime.topic(), 7))
      or public.is_host(substr(realtime.topic(), 7))
      or public.is_allowed(substr(realtime.topic(), 7))
      or exists (select 1 from public.requests r
                 where r.group_code = substr(realtime.topic(), 7) and r.user_id = auth.uid())
    )
  );

-- بيانات المستخدم المحفوظة بعد تسجيل الدخول (الاسم، الورد الشخصي، المهام، الإعدادات)
create table if not exists public.profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
create policy "profiles: read own" on public.profiles
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "profiles: insert own" on public.profiles
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "profiles: update own" on public.profiles
  for update to authenticated using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- حذف الحساب من داخل التطبيق
create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'not signed in'; end if;
  delete from public.nudges      where group_code in (select code from public.groups where owner_id = me);
  delete from public.completions where group_code in (select code from public.groups where owner_id = me);
  delete from public.requests    where group_code in (select code from public.groups where owner_id = me);
  delete from public.allowed     where group_code in (select code from public.groups where owner_id = me);
  delete from public.members     where group_code in (select code from public.groups where owner_id = me);
  delete from public.groups      where owner_id = me;
  delete from public.nudges      where from_id = me or to_id = me;
  delete from public.completions where user_id = me;
  delete from public.requests    where user_id = me;
  delete from public.allowed     where user_id = me;
  delete from public.members     where user_id = me;
  delete from public.profiles    where user_id = me;
  delete from auth.users where id = me;
end; $$;
revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- ---------- حد رسائل رفيق ----------
-- count: رسائل المستخدم (الحد ٣٠). calls: كل استدعاء للنموذج (الحد ١٥٠).
-- لا سياسات RLS: لا يصل له إلا الخادم (service_role) عبر الدالتين أدناه، والعدّ ذرّي.
create table if not exists public.ai_usage (
  user_id uuid not null references auth.users (id) on delete cascade,
  day date not null,
  count int not null default 0,
  calls int not null default 0,
  primary key (user_id, day)
);
alter table public.ai_usage add column if not exists calls int not null default 0;
alter table public.ai_usage enable row level security;
revoke all on public.ai_usage from anon, authenticated;

create or replace function public.take_ai_quota(p_user uuid, p_day date, p_user_turn boolean, p_limit int, p_call_limit int)
returns int language sql security definer set search_path = public as $$
  insert into ai_usage(user_id, day, count, calls)
  values (p_user, p_day, case when p_user_turn then 1 else 0 end, 1)
  on conflict (user_id, day) do update
    set count = ai_usage.count + case when p_user_turn then 1 else 0 end,
        calls = ai_usage.calls + 1
    where ai_usage.calls < p_call_limit
      and (not p_user_turn or ai_usage.count < p_limit)
  returning count;
$$;

create or replace function public.refund_ai_quota(p_user uuid, p_day date, p_user_turn boolean)
returns void language sql security definer set search_path = public as $$
  update ai_usage set count = greatest(count - case when p_user_turn then 1 else 0 end, 0),
                      calls = greatest(calls - 1, 0)
  where user_id = p_user and day = p_day;
$$;

revoke all on function public.take_ai_quota(uuid, date, boolean, int, int) from public, anon, authenticated;
revoke all on function public.refund_ai_quota(uuid, date, boolean) from public, anon, authenticated;
grant execute on function public.take_ai_quota(uuid, date, boolean, int, int) to service_role;
grant execute on function public.refund_ai_quota(uuid, date, boolean) to service_role;

-- ---------- مجموعات عامة وخاصة ----------
-- عامة: أي شخص معه الرابط ينضم مباشرة. خاصة (الافتراضي): بموافقة المضيف.
alter table public.groups add column if not exists is_public boolean not null default false;

create or replace function public.is_public_group(gcode text)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select g.is_public from public.groups g where g.code = gcode), false);
$$;
revoke execute on function public.is_public_group(text) from public, anon;
grant execute on function public.is_public_group(text) to authenticated;

drop policy if exists members_insert on public.members;
create policy members_insert on public.members for insert to authenticated
  with check (user_id = auth.uid()
              and (public.is_host(group_code) or public.is_allowed(group_code) or public.is_public_group(group_code)));

drop policy if exists members_update on public.members;
create policy members_update on public.members for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid()
              and (public.is_host(group_code) or public.is_allowed(group_code) or public.is_public_group(group_code)));

drop function if exists public.group_preview(text);
create function public.group_preview(gcode text)
returns table (name text, pages_per_day int, start_date date, is_public boolean)
language sql stable security definer set search_path = public as $$
  select g.name, g.pages_per_day, g.start_date, g.is_public from public.groups g where g.code = gcode;
$$;
revoke all on function public.group_preview(text) from public, anon;
grant execute on function public.group_preview(text) to authenticated;

-- مغادرة المجموعة بلا موافقة المضيف. إذا غادر المضيف صار أقدم عضو بعده هو المضيف،
-- وإذا لم يبق أحد تُحذف المجموعة. ترجع: left / transferred / deleted / missing.
create or replace function public.leave_group(gcode text) returns text
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); owner uuid; next_owner uuid;
begin
  if me is null then raise exception 'not signed in'; end if;
  select owner_id into owner from public.groups where code = gcode;
  if owner is null then return 'missing'; end if;
  if owner = me then
    select user_id into next_owner from public.members
      where group_code = gcode and user_id <> me order by joined_at asc limit 1;
    if next_owner is null then delete from public.groups where code = gcode; return 'deleted'; end if;
    update public.groups set owner_id = next_owner where code = gcode;
  end if;
  delete from public.completions where group_code = gcode and user_id = me;
  delete from public.nudges where group_code = gcode and (from_id = me or to_id = me);
  delete from public.requests where group_code = gcode and user_id = me;
  delete from public.allowed where group_code = gcode and user_id = me;
  delete from public.members where group_code = gcode and user_id = me;
  return case when owner = me then 'transferred' else 'left' end;
end $$;
revoke all on function public.leave_group(text) from public, anon;
grant execute on function public.leave_group(text) to authenticated;

-- حذف المجموعة نهائياً (للمضيف فقط)؛ السجلات تُحذف بـ on delete cascade.
create or replace function public.delete_group(gcode text) returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from public.groups where code = gcode and owner_id = auth.uid();
  if not found then raise exception 'not the host'; end if;
end $$;
revoke all on function public.delete_group(text) from public, anon;
grant execute on function public.delete_group(text) to authenticated;

-- إشعارات الويب (Web Push) لمستخدمي الموقع، خصوصاً الآيفون بعد إضافة الموقع للشاشة الرئيسية.
-- الجهاز يحسب مواعيد تذكيراته (١٠ أيام قادمة) ويرفعها إلى push_queue، والخادم يرسلها في وقتها.
create extension if not exists pg_cron;
create extension if not exists pg_net;

create table if not exists public.push_subs (
  endpoint text primary key,
  user_id uuid not null references auth.users on delete cascade,
  p256dh text not null,
  auth text not null,
  created_at timestamptz not null default now()
);
create index if not exists push_subs_user on public.push_subs(user_id);

create table if not exists public.push_queue (
  id bigserial primary key,
  user_id uuid not null references auth.users on delete cascade,
  at timestamptz not null,
  title text not null,
  body text not null
);
create index if not exists push_queue_at on public.push_queue(at);
create index if not exists push_queue_user on public.push_queue(user_id);

-- بلا سياسات RLS: الوصول عبر الدوال فقط.
alter table public.push_subs enable row level security;
alter table public.push_queue enable row level security;

create or replace function public.save_push_sub(p_endpoint text, p_p256dh text, p_auth text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if p_endpoint !~ '^https://' or length(p_endpoint) > 1000 then raise exception 'bad endpoint'; end if;
  insert into public.push_subs(endpoint, user_id, p256dh, auth)
  values (p_endpoint, auth.uid(), p_p256dh, p_auth)
  on conflict (endpoint) do update set user_id = excluded.user_id, p256dh = excluded.p256dh, auth = excluded.auth;
end $$;

create or replace function public.remove_push_sub(p_endpoint text) returns void
language sql security definer set search_path = public as $$
  delete from public.push_subs where endpoint = p_endpoint and user_id = auth.uid();
$$;

-- يستبدل كل تذكيرات المستخدم القادمة بالقائمة الجديدة: [{"at": "...Z", "title": "...", "body": "..."}]
create or replace function public.set_push_queue(items jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); n int;
begin
  if me is null then raise exception 'not signed in'; end if;
  if jsonb_typeof(items) <> 'array' or jsonb_array_length(items) > 400 then raise exception 'bad items'; end if;
  delete from public.push_queue where user_id = me;
  insert into public.push_queue(user_id, at, title, body)
  select me, (e->>'at')::timestamptz, left(e->>'title', 120), left(e->>'body', 300)
  from jsonb_array_elements(items) e
  where (e->>'at')::timestamptz > now() and (e->>'at')::timestamptz < now() + interval '15 days'
    and coalesce(e->>'title', '') <> '';
  get diagnostics n = row_count;
  return n;
end $$;

-- للخادم فقط: يأخذ التذكيرات التي حان وقتها ويحذفها (القديمة جداً تُحذف بلا إرسال).
create or replace function public.take_due_pushes() returns table(endpoint text, p256dh text, auth text, title text, body text)
language plpgsql security definer set search_path = public as $$
begin
  return query
  with due as (
    delete from public.push_queue q where q.at <= now() returning q.user_id, q.at, q.title, q.body
  )
  select s.endpoint, s.p256dh, s.auth, d.title, d.body
  from due d join public.push_subs s on s.user_id = d.user_id
  where d.at > now() - interval '20 minutes';
end $$;

create or replace function public.drop_push_sub(p_endpoint text) returns void
language sql security definer set search_path = public as $$
  delete from public.push_subs where endpoint = p_endpoint;
$$;

-- مفاتيح الإرسال من Vault (للخادم فقط).
create or replace function public.push_secret(p_name text) returns text
language sql security definer set search_path = public as $$
  select decrypted_secret from vault.decrypted_secrets where name = p_name and p_name in ('vapid_keys', 'push_cron_secret');
$$;

revoke all on function public.save_push_sub(text, text, text) from public, anon;
revoke all on function public.remove_push_sub(text) from public, anon;
revoke all on function public.set_push_queue(jsonb) from public, anon;
grant execute on function public.save_push_sub(text, text, text) to authenticated;
grant execute on function public.remove_push_sub(text) to authenticated;
grant execute on function public.set_push_queue(jsonb) to authenticated;
revoke all on function public.take_due_pushes() from public, anon, authenticated;
revoke all on function public.drop_push_sub(text) from public, anon, authenticated;
revoke all on function public.push_secret(text) from public, anon, authenticated;
grant execute on function public.take_due_pushes() to service_role;
grant execute on function public.drop_push_sub(text) to service_role;
grant execute on function public.push_secret(text) to service_role;

-- المفاتيح في Vault (لا تُكتب هنا): vault.create_secret('<VAPID JWK>', 'vapid_keys') و vault.create_secret('<random>', 'push_cron_secret').
-- الإرسال كل دقيقة عبر دالة push-send:
-- select cron.schedule('push-send', '* * * * *', $$
--   select net.http_post(
--     url := 'https://yzxyfpohvjaunjvrtwpw.supabase.co/functions/v1/push-send',
--     headers := jsonb_build_object('x-cron-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'push_cron_secret')),
--     timeout_milliseconds := 20000)
--   where exists (select 1 from public.push_queue where at <= now());
-- $$);

-- تشديد أمان قاعدة البيانات (مراجعة ٢٢ ديسمبر ٢٠٢٦).
-- طُبّق على القاعدة الفعلية (migration: security_hardening). يُشغَّل مرة واحدة بعد ما سبق.
begin;

-- ١) أقل صلاحية: الزائر بلا جلسة (anon) لا يحتاج أي جدول، والمستخدم يأخذ ما يستعمله التطبيق فقط.
revoke all on public.groups, public.members, public.completions, public.allowed,
  public.requests, public.nudges, public.profiles, public.push_subs, public.push_queue from anon;
revoke all on public.push_subs, public.push_queue from authenticated;
revoke all on sequence public.push_queue_id_seq from anon, authenticated;
revoke truncate, references, trigger on public.groups, public.members, public.completions, public.allowed,
  public.requests, public.nudges, public.profiles from authenticated;
revoke update on public.completions, public.allowed, public.nudges from authenticated;
revoke delete on public.nudges, public.groups, public.profiles from authenticated;
-- المضيف يعدّل الإعدادات فقط؛ الرمز والمالك يتغيران عبر leave_group وحدها.
revoke update on public.groups from authenticated;
grant update (name, pages_per_day, start_date, is_public) on public.groups to authenticated;
-- الجداول والدوال الجديدة لا تُفتح للزائر تلقائياً.
alter default privileges in schema public revoke all on tables from anon;
alter default privileges in schema public revoke all on sequences from anon;
alter default privileges in schema public revoke execute on functions from anon;

-- ٢) حدود القيم
alter table public.groups add constraint groups_total_pages_check check (total_pages = 604);
alter table public.allowed add constraint allowed_name_check check (char_length(name) between 1 and 24);
alter table public.profiles add constraint profiles_data_check
  check (jsonb_typeof(data) = 'object' and octet_length(data::text) <= 1000000);

-- ٣) شرط الدخول يُفرض على الخادم أيضاً (كان في الواجهة فقط)، مع حد لعدد المجموعات والطلبات.
create or replace function public.is_signed_in() returns boolean
language sql stable set search_path = '' as $$
  select auth.uid() is not null and not coalesce((auth.jwt()->>'is_anonymous')::boolean, false);
$$;
create or replace function public.under_limit(kind text) returns boolean
language sql stable security definer set search_path = '' as $$
  select case kind
    when 'groups' then (select count(*) from public.groups where owner_id = auth.uid()) < 20
    when 'requests' then (select count(*) from public.requests where user_id = auth.uid()) < 20
    else false end;
$$;
create or replace function public.is_group_member(gcode text, uid uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select public.is_member(gcode)
    and exists (select 1 from public.members m where m.group_code = gcode and m.user_id = uid);
$$;
revoke all on function public.is_signed_in(), public.under_limit(text), public.is_group_member(text, uuid) from public, anon;
grant execute on function public.is_signed_in(), public.under_limit(text), public.is_group_member(text, uuid) to authenticated;

alter policy groups_insert on public.groups
  with check (owner_id = (select auth.uid()) and (select public.is_signed_in()) and (select public.under_limit('groups')));
alter policy members_insert on public.members
  with check (user_id = (select auth.uid()) and (select public.is_signed_in())
              and (public.is_host(group_code) or public.is_allowed(group_code) or public.is_public_group(group_code)));
alter policy requests_insert on public.requests
  with check (user_id = (select auth.uid()) and (select public.is_signed_in()) and (select public.under_limit('requests')));

-- ٤) الإنجاز والتذكير لليوم الحالي فقط (± يوم لفرق التوقيت)، والتذكير لعضو في نفس المجموعة.
alter policy completions_insert on public.completions
  with check (user_id = (select auth.uid()) and public.is_member(group_code)
              and day between current_date - 1 and current_date + 1);
alter policy nudges_insert on public.nudges
  with check (from_id = (select auth.uid()) and public.is_group_member(group_code, to_id)
              and day between current_date - 1 and current_date + 1);

-- ٥) اشتراك الإشعارات: خدمات المتصفحات المعروفة فقط (كان أي رابط https)، و١٠ أجهزة لكل مستخدم.
create or replace function public.save_push_sub(p_endpoint text, p_p256dh text, p_auth text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if length(p_endpoint) > 1000 or p_endpoint !~
     '^https://(fcm\.googleapis\.com|([a-z0-9-]+\.)*push\.apple\.com|updates\.push\.services\.mozilla\.com|([a-z0-9-]+\.)+notify\.windows\.com)/'
  then raise exception 'bad endpoint'; end if;
  if p_p256dh !~ '^[A-Za-z0-9_=-]{80,100}$' or p_auth !~ '^[A-Za-z0-9_=-]{16,40}$' then raise exception 'bad keys'; end if;
  if (select count(*) from public.push_subs s where s.user_id = auth.uid() and s.endpoint <> p_endpoint) >= 10 then
    raise exception 'too many devices';
  end if;
  insert into public.push_subs(endpoint, user_id, p256dh, auth)
  values (p_endpoint, auth.uid(), p_p256dh, p_auth)
  on conflict (endpoint) do update set user_id = excluded.user_id, p256dh = excluded.p256dh, auth = excluded.auth;
end $$;

commit;

-- «ذكّره» يصل إشعاراً على جوال العضو، ويمكن تكراره (migration: nudge_push، ٢٥ ديسمبر ٢٠٢٦).
-- التذكير يدخل push_queue فيرسله push-send خلال دقيقة. nudge_from = من أرسله (فارغ لتذكيرات الجهاز نفسه).
-- الفهرس الفريد يمنع تذكيرين معلّقين من نفس الشخص لنفس العضو، فأقصى تكرار مرة كل دقيقة.
begin;
alter table public.push_queue add column if not exists nudge_from uuid references auth.users on delete cascade;
create unique index if not exists push_queue_nudge on public.push_queue(nudge_from, user_id) where nudge_from is not null;

-- يرجع: sent (سيصل إشعاراً)، app_only (ما فعّل الإشعارات، فيظهر له داخل التطبيق فقط)، wait (تذكير سابق لم يُرسل بعد)، done (أنهى ورده).
create or replace function public.nudge_member(gcode text, target uuid, p_day date) returns text
language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); my_name text; g_name text;
begin
  if me is null or target = me or not public.is_group_member(gcode, target) then raise exception 'not allowed' using errcode = '42501'; end if;
  if p_day is null or p_day not between current_date - 1 and current_date + 1 then raise exception 'bad day'; end if;
  if exists (select 1 from public.completions c where c.group_code = gcode and c.user_id = target and c.day = p_day) then return 'done'; end if;

  insert into public.nudges(group_code, from_id, to_id, day) values (gcode, me, target, p_day) on conflict do nothing;
  if not exists (select 1 from public.push_subs s where s.user_id = target) then return 'app_only'; end if;

  select m.name into my_name from public.members m where m.group_code = gcode and m.user_id = me;
  select g.name into g_name from public.groups g where g.code = gcode;
  insert into public.push_queue(user_id, at, title, body, nudge_from)
  values (target, now(), 'تذكير بورد اليوم', left('من ' || my_name || ' في «' || g_name || '»', 300), me)
  on conflict (nudge_from, user_id) where nudge_from is not null do nothing;
  return case when found then 'sent' else 'wait' end;
end $$;
revoke all on function public.nudge_member(text, uuid, date) from public, anon;
grant execute on function public.nudge_member(text, uuid, date) to authenticated;

-- مزامنة تذكيرات الجهاز لا تحذف تذكيراً أرسله عضو ولم يصل بعد.
create or replace function public.set_push_queue(items jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); n int;
begin
  if me is null then raise exception 'not signed in'; end if;
  if jsonb_typeof(items) <> 'array' or jsonb_array_length(items) > 400 then raise exception 'bad items'; end if;
  delete from public.push_queue where user_id = me and nudge_from is null;
  insert into public.push_queue(user_id, at, title, body)
  select me, (e->>'at')::timestamptz, left(e->>'title', 120), left(e->>'body', 300)
  from jsonb_array_elements(items) e
  where (e->>'at')::timestamptz > now() and (e->>'at')::timestamptz < now() + interval '15 days'
    and coalesce(e->>'title', '') <> '';
  get diagnostics n = row_count;
  return n;
end $$;
commit;
