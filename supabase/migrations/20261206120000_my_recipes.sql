-- Versões pessoais das receitas (editar os alimentos de uma receita):
-- v = versão usada sempre que a receita aparece; d = alterações só de um dia (por data)
alter table public.profiles
  add column if not exists my_recipes jsonb not null default '{}'::jsonb;

alter table public.profiles
  drop constraint if exists profiles_my_recipes_size;
alter table public.profiles
  add constraint profiles_my_recipes_size
  check (jsonb_typeof(my_recipes) = 'object' and pg_column_size(my_recipes) < 262144);
