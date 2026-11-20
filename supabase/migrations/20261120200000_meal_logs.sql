-- Refeições marcadas como comidas (por dia), para descontar à meta diária de calorias
create table public.meal_logs (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  log_date date not null,
  recipe_id text not null references public.recipes(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (user_id, log_date, recipe_id)
);
create index meal_logs_user_date_idx on public.meal_logs (user_id, log_date);
create index meal_logs_recipe_idx on public.meal_logs (recipe_id);
alter table public.meal_logs enable row level security;
create policy "own meals read" on public.meal_logs for select to authenticated using ((select auth.uid()) = user_id);
create policy "own meals insert" on public.meal_logs for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "own meals update" on public.meal_logs for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "own meals delete" on public.meal_logs for delete to authenticated using ((select auth.uid()) = user_id);
