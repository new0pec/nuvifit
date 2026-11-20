-- Brisa Fit: esquema principal (aplicado no projeto Supabase brisa-fit, eu-central-1)
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text,
  goal text not null default 'massa' check (goal in ('massa','perder','definir')),
  level text not null default 'ini' check (level in ('ini','int','adv')),
  place text not null default 'casa' check (place in ('casa','gin')),
  days smallint not null default 4 check (days between 3 and 5),
  minutes smallint not null default 20 check (minutes in (15,20,30,45)),
  age smallint check (age between 14 and 90),
  height_cm smallint check (height_cm between 130 and 210),
  start_weight_kg numeric(5,1) check (start_weight_kg between 35 and 200),
  target_weight_kg numeric(5,1) check (target_weight_kg between 35 and 200),
  lang text not null default 'pt' check (lang in ('pt','en')),
  theme text not null default 'auto' check (theme in ('auto','light','dark')),
  subscription text not null default 'none' check (subscription in ('none','free','trial','active','cancelled')),
  billing_plan text check (billing_plan in ('anual','mensal')),
  trial_ends_on date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table public.food_preferences (
  user_id uuid primary key references auth.users(id) on delete cascade,
  allergies text[] not null default '{}',
  dislikes text[] not null default '{}',
  likes text[] not null default '{}',
  other_excluded text[] not null default '{}',
  updated_at timestamptz not null default now()
);
create table public.weight_entries (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  entry_date date not null,
  weight_kg numeric(5,1) not null check (weight_kg between 35 and 200),
  created_at timestamptz not null default now(),
  unique (user_id, entry_date)
);
create index weight_entries_user_date_idx on public.weight_entries (user_id, entry_date);
create table public.workout_sessions (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  session_date date not null,
  plan_day smallint,
  routine text not null default 'plan' check (routine in ('plan','floor')),
  completed_at timestamptz not null default now()
);
create index workout_sessions_user_date_idx on public.workout_sessions (user_id, session_date);
create table public.exercises (
  id text primary key, name_pt text not null, name_en text not null,
  muscles_pt text, muscles_en text, kind text not null check (kind in ('reps','time')),
  cues_pt jsonb not null default '[]', cues_en jsonb not null default '[]', has_gif boolean not null default false
);
create table public.recipes (
  id text primary key, name_pt text not null, name_en text not null,
  meal text not null check (meal in ('pequeno-almoco','almoco','jantar','lanche')),
  minutes smallint not null, kcal smallint not null, protein_g smallint not null, carbs_g smallint not null, fat_g smallint not null,
  goals text[] not null default '{}', allergens text[] not null default '{}'
);
create or replace function public.touch_updated_at() returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end; $$;
create trigger profiles_touch before update on public.profiles for each row execute function public.touch_updated_at();
create trigger food_prefs_touch before update on public.food_preferences for each row execute function public.touch_updated_at();
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, name) values (new.id, new.raw_user_meta_data->>'name');
  insert into public.food_preferences (user_id) values (new.id);
  return new;
end; $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();
alter table public.profiles enable row level security;
alter table public.food_preferences enable row level security;
alter table public.weight_entries enable row level security;
alter table public.workout_sessions enable row level security;
alter table public.exercises enable row level security;
alter table public.recipes enable row level security;
create policy "own profile read" on public.profiles for select to authenticated using ((select auth.uid()) = id);
create policy "own profile update" on public.profiles for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);
create policy "own prefs read" on public.food_preferences for select to authenticated using ((select auth.uid()) = user_id);
create policy "own prefs update" on public.food_preferences for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "own weights read" on public.weight_entries for select to authenticated using ((select auth.uid()) = user_id);
create policy "own weights insert" on public.weight_entries for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "own weights update" on public.weight_entries for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "own weights delete" on public.weight_entries for delete to authenticated using ((select auth.uid()) = user_id);
create policy "own sessions read" on public.workout_sessions for select to authenticated using ((select auth.uid()) = user_id);
create policy "own sessions insert" on public.workout_sessions for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "own sessions delete" on public.workout_sessions for delete to authenticated using ((select auth.uid()) = user_id);
create policy "content readable" on public.exercises for select to anon, authenticated using (true);
create policy "content readable" on public.recipes for select to anon, authenticated using (true);
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.touch_updated_at() from public, anon, authenticated;
