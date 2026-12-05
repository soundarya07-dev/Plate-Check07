-- Plate Check: Supabase schema
-- Run this once in your Supabase project: Dashboard -> SQL Editor -> New query -> paste -> Run.

-- 1. Tables -----------------------------------------------------------------
create table if not exists public.profiles (
  id          uuid primary key references auth.users on delete cascade,
  role        text not null default 'client' check (role in ('client','coach')),
  name        text default '',
  email       text,
  coach_id    uuid references public.profiles(id) on delete set null,
  coach_code  text unique,
  created_at  timestamptz default now()
);

-- one row per user per day: meals, steps, water, sleep, workout, mood
create table if not exists public.daily (
  user_id    uuid references auth.users on delete cascade,
  day        date,
  data       jsonb not null default '{}'::jsonb,
  updated_at timestamptz default now(),
  primary key (user_id, day)
);

-- other saved settings: profile & goals, weight log, meal plans, etc.
create table if not exists public.kv (
  user_id    uuid references auth.users on delete cascade,
  key        text,
  value      jsonb,
  updated_at timestamptz default now(),
  primary key (user_id, key)
);

-- messages from a coach to a client
create table if not exists public.coach_notes (
  id         bigint generated always as identity primary key,
  coach_id   uuid references public.profiles(id) on delete cascade,
  client_id  uuid references public.profiles(id) on delete cascade,
  body       text not null check (length(body) between 1 and 2000),
  created_at timestamptz default now()
);

alter table public.profiles    enable row level security;
alter table public.daily       enable row level security;
alter table public.kv          enable row level security;
alter table public.coach_notes enable row level security;

-- 2. Helpers ----------------------------------------------------------------
create or replace function public.my_coach_of(uid uuid) returns uuid
language sql security definer stable set search_path = public as $$
  select coach_id from profiles where id = uid
$$;

-- new sign-up -> profile row (role comes from sign-up form; coaches get a code)
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare r text := coalesce(new.raw_user_meta_data->>'role', 'client');
begin
  if r not in ('client','coach') then r := 'client'; end if;
  insert into profiles (id, role, name, email, coach_code)
  values (new.id, r, coalesce(new.raw_user_meta_data->>'name',''), new.email,
          case when r = 'coach' then 'COACH-' || upper(substr(md5(random()::text || new.id::text), 1, 5)) end);
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- client joins a coach with the coach's code
create or replace function public.join_coach(code text) returns json
language plpgsql security definer set search_path = public as $$
declare c profiles;
begin
  select * into c from profiles where coach_code = upper(trim(code)) and role = 'coach';
  if c.id is null then raise exception 'No coach found with that code'; end if;
  if c.id = auth.uid() then raise exception 'You cannot join yourself'; end if;
  update profiles set coach_id = c.id where id = auth.uid() and role = 'client';
  return json_build_object('id', c.id, 'name', c.name);
end $$;

create or replace function public.leave_coach() returns void
language sql security definer set search_path = public as $$
  update profiles set coach_id = null where id = auth.uid()
$$;

-- coach removes a client from their list
create or replace function public.remove_client(cid uuid) returns void
language sql security definer set search_path = public as $$
  update profiles set coach_id = null where id = cid and coach_id = auth.uid()
$$;

revoke execute on function public.my_coach_of(uuid), public.join_coach(text),
  public.leave_coach(), public.remove_client(uuid) from public, anon;
grant execute on function public.my_coach_of(uuid), public.join_coach(text),
  public.leave_coach(), public.remove_client(uuid) to authenticated;

-- 3. Who can see what -------------------------------------------------------
-- profiles: yourself, your clients (if coach), your coach (if client)
drop policy if exists "own profile" on public.profiles;
drop policy if exists "coach sees clients" on public.profiles;
drop policy if exists "client sees coach" on public.profiles;
drop policy if exists "update own name" on public.profiles;
create policy "own profile"         on public.profiles for select using (id = auth.uid());
create policy "coach sees clients"  on public.profiles for select using (coach_id = auth.uid());
create policy "client sees coach"   on public.profiles for select using (id = public.my_coach_of(auth.uid()));
create policy "update own name"     on public.profiles for update using (id = auth.uid()) with check (id = auth.uid());
-- only the name can be changed directly; role / coach / code only through the functions above
revoke insert, update, delete on public.profiles from anon, authenticated;
grant update (name) on public.profiles to authenticated;

-- daily logs: owner full access, coach read-only
drop policy if exists "own daily" on public.daily;
drop policy if exists "coach reads daily" on public.daily;
create policy "own daily"         on public.daily for all    using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "coach reads daily" on public.daily for select using (public.my_coach_of(user_id) = auth.uid());

-- settings: owner full access; coach reads only profile/goals, weight log and meal plans
drop policy if exists "own kv" on public.kv;
drop policy if exists "coach reads kv" on public.kv;
create policy "own kv"         on public.kv for all    using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "coach reads kv" on public.kv for select using (
  public.my_coach_of(user_id) = auth.uid() and (key in ('prof','weights') or key like 'plan\_%'));

-- coach notes: coach writes to own clients; both sides read
drop policy if exists "read notes" on public.coach_notes;
drop policy if exists "coach writes notes" on public.coach_notes;
drop policy if exists "coach deletes notes" on public.coach_notes;
create policy "read notes"          on public.coach_notes for select using (coach_id = auth.uid() or client_id = auth.uid());
create policy "coach writes notes"  on public.coach_notes for insert with check (coach_id = auth.uid() and public.my_coach_of(client_id) = auth.uid());
create policy "coach deletes notes" on public.coach_notes for delete using (coach_id = auth.uid());
