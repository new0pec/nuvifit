alter table public.profiles add column if not exists shopping jsonb;
alter table public.profiles add column if not exists meal_plan jsonb;
alter table public.profiles drop constraint if exists profiles_shopping_size;
alter table public.profiles add constraint profiles_shopping_size check (shopping is null or pg_column_size(shopping) < 65536);
alter table public.profiles drop constraint if exists profiles_meal_plan_size;
alter table public.profiles add constraint profiles_meal_plan_size check (meal_plan is null or pg_column_size(meal_plan) < 16384);
