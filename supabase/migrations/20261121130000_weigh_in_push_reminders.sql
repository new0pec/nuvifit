-- Lembretes por notificação para registar o peso a meio da semana de treino
-- (aplicada no projeto; o segredo do agendamento e as chaves VAPID ficam no Vault)
create extension if not exists pg_cron;
create extension if not exists pg_net;

create table public.push_subscriptions (
  endpoint text primary key,
  p256dh text not null,
  auth text not null,
  user_id uuid references auth.users(id) on delete cascade,
  days smallint not null default 4 check (days between 3 and 7),
  tz text not null default 'Europe/Lisbon',
  lang text not null default 'pt' check (lang in ('pt','en')),
  last_weighed date,
  last_sent date,
  last_test timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index push_subscriptions_user_idx on public.push_subscriptions (user_id);
alter table public.push_subscriptions enable row level security;
revoke all on public.push_subscriptions from anon, authenticated;

select vault.create_secret(encode(extensions.gen_random_bytes(24),'hex'), 'push_cron', 'Chave do agendamento dos lembretes');

create or replace function public.push_get_secret(p_name text)
returns text language plpgsql security definer set search_path = '' as $$
begin
  if p_name not in ('push_vapid_public','push_vapid_private','push_cron') then raise exception 'not allowed'; end if;
  return (select decrypted_secret from vault.decrypted_secrets where name = p_name limit 1);
end $$;
create or replace function public.push_set_secret(p_name text, p_value text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_name not in ('push_vapid_public','push_vapid_private') then raise exception 'not allowed'; end if;
  if exists (select 1 from vault.secrets where name = p_name) then return; end if;
  perform vault.create_secret(p_value, p_name, 'Chave VAPID das notificações');
end $$;
revoke all on function public.push_get_secret(text) from public, anon, authenticated;
revoke all on function public.push_set_secret(text, text) from public, anon, authenticated;
grant execute on function public.push_get_secret(text) to service_role;
grant execute on function public.push_set_secret(text, text) to service_role;

select cron.schedule('weigh-in-reminder', '0 * * * *', $cron$
  select net.http_post(
    url := 'https://ruacruhgxshtmwnobqbq.supabase.co/functions/v1/push',
    headers := jsonb_build_object('Content-Type','application/json','x-cron-secret',(select decrypted_secret from vault.decrypted_secrets where name = 'push_cron' limit 1)),
    body := '{"action":"cron"}'::jsonb,
    timeout_milliseconds := 20000
  );
$cron$);
