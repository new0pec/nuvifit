-- Exercícios favoritos e pratos guardados ficam na conta (aparecem noutros dispositivos)
alter table public.profiles
  add column if not exists fav_exercises text[] not null default '{}',
  add column if not exists use_favorites boolean not null default true,
  add column if not exists my_plates jsonb not null default '[]'::jsonb;

-- Pratos construídos e guardados numa refeição (contam nas calorias do dia)
create table if not exists public.plate_logs (
  user_id uuid not null references auth.users(id) on delete cascade,
  id text not null,
  log_date date not null,
  meal text not null,
  name text not null,
  kcal integer not null,
  protein numeric not null default 0,
  carbs numeric not null default 0,
  fat numeric not null default 0,
  items jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  primary key (user_id, id)
);
create index if not exists plate_logs_user_date_idx on public.plate_logs (user_id, log_date);
alter table public.plate_logs enable row level security;
create policy "own plates read" on public.plate_logs for select to authenticated using ((select auth.uid()) = user_id);
create policy "own plates insert" on public.plate_logs for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "own plates update" on public.plate_logs for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "own plates delete" on public.plate_logs for delete to authenticated using ((select auth.uid()) = user_id);
