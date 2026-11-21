-- Tabela da Composição de Alimentos (INSA, BDCA v7.1 – 2026), valores por 100 g de parte edível.
-- Dados importados uma vez a partir de https://portfir.insa.min-saude.pt (1376 alimentos).
create table if not exists public.foods (
  cod int primary key,
  nome text not null,
  grupo text,
  subgrupo text,
  categoria text,
  kcal numeric,
  gordura numeric,
  hidratos numeric,
  acucares numeric,
  fibra numeric,
  proteina numeric,
  sal numeric,
  fonte text not null default 'INSA TCA v7.1 (2026)',
  updated_at timestamptz not null default now()
);
alter table public.foods enable row level security;
drop policy if exists "foods are public" on public.foods;
create policy "foods are public" on public.foods for select to anon, authenticated using (true);
grant select on public.foods to anon, authenticated;
