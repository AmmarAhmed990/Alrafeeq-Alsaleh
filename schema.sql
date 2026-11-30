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
-- you can rename yourself; the host removes.
drop policy if exists members_select on public.members;
create policy members_select on public.members for select to authenticated
  using (public.is_member(group_code) or public.is_host(group_code));
drop policy if exists members_insert on public.members;
create policy members_insert on public.members for insert to authenticated
  with check (user_id = auth.uid() and (public.is_host(group_code) or public.is_allowed(group_code)));
drop policy if exists members_update on public.members;
create policy members_update on public.members for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists members_delete on public.members;
create policy members_delete on public.members for delete to authenticated
  using (public.is_host(group_code));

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
  using (public.is_host(group_code));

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
do $$
declare t text;
begin
  foreach t in array array['groups','members','completions','allowed','requests','nudges'] loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', t);
    exception when duplicate_object then null;
    end;
  end loop;
end $$;

-- Deleted rows carry only the primary key unless full replica identity is set.
alter table public.completions replica identity full;
alter table public.members     replica identity full;
alter table public.requests    replica identity full;
alter table public.allowed     replica identity full;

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
