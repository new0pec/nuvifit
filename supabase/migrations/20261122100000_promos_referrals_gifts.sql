-- Aplicada via MCP: estados de subscrição, preço de fundadora, pausa/meio preço, convites e cartões-presente
alter table public.profiles drop constraint profiles_subscription_check;
alter table public.profiles add constraint profiles_subscription_check check (subscription = any (array['none','free','trial','active','paused','gift','cancelled']));
alter table public.profiles
  add column if not exists sub_until date,
  add column if not exists pause_until date,
  add column if not exists sub_promo text,
  add column if not exists price_eur numeric(6,2),
  add column if not exists half_until date,
  add column if not exists referral_code text unique check (referral_code ~ '^[A-Z0-9]{6}$'),
  add column if not exists referred_by text check (referred_by ~ '^[A-Z0-9]{6}$');
create table if not exists public.gift_codes(code text primary key check (code ~ '^[A-Z0-9-]{6,20}$'),months smallint not null check (months between 1 and 24),created_at timestamptz not null default now(),redeemed_by uuid references auth.users(id) on delete set null,redeemed_at timestamptz);
alter table public.gift_codes enable row level security;
create or replace function public.redeem_gift(p_code text) returns smallint language plpgsql security definer set search_path = public as $$
declare m smallint; begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  update gift_codes set redeemed_by = auth.uid(), redeemed_at = now() where code = upper(trim(p_code)) and redeemed_by is null returning months into m;
  if m is null then raise exception 'invalid_code'; end if; return m; end $$;
revoke all on function public.redeem_gift(text) from public, anon; grant execute on function public.redeem_gift(text) to authenticated;
create or replace function public.referral_count() returns integer language sql security definer set search_path = public stable as $$
  select count(*)::int from profiles p where p.referred_by is not null and p.referred_by = (select referral_code from profiles where id = auth.uid()); $$;
revoke all on function public.referral_count() from public, anon; grant execute on function public.referral_count() to authenticated;
