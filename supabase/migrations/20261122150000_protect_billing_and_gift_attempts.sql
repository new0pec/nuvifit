-- Aplicada via MCP (auditoria de segurança run-1).
-- 1) Colunas de subscrição e convites só alteráveis pelo service_role.
create or replace function public.protect_profile_billing()
returns trigger language plpgsql set search_path = '' as $$
begin
  if coalesce(auth.role(), '') = 'service_role' or current_user in ('postgres','supabase_admin') then return new; end if;
  new.subscription := old.subscription; new.billing_plan := old.billing_plan; new.trial_ends_on := old.trial_ends_on;
  new.sub_until := old.sub_until; new.pause_until := old.pause_until; new.sub_promo := old.sub_promo;
  new.price_eur := old.price_eur; new.half_until := old.half_until;
  if old.referral_code is not null then new.referral_code := old.referral_code; end if;
  if old.referred_by is not null then new.referred_by := old.referred_by;
  elsif new.referred_by is not null and new.referred_by = new.referral_code then new.referred_by := null; end if;
  return new;
end $$;
revoke all on function public.protect_profile_billing() from public, anon, authenticated;
drop trigger if exists profiles_protect_billing on public.profiles;
create trigger profiles_protect_billing before update on public.profiles for each row execute function public.protect_profile_billing();

-- 2) Códigos de oferta: máximo 10 tentativas falhadas por hora e por conta; devolve 0 (inválido) ou -1 (bloqueado).
create table if not exists public.gift_attempts(user_id uuid not null references auth.users(id) on delete cascade, at timestamptz not null default now());
create index if not exists gift_attempts_user_at on public.gift_attempts(user_id, at);
alter table public.gift_attempts enable row level security;
revoke all on public.gift_attempts from anon, authenticated;
create or replace function public.redeem_gift(p_code text)
returns smallint language plpgsql security definer set search_path = public as $$
declare m smallint; fails int;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  select count(*) into fails from gift_attempts where user_id = auth.uid() and at > now() - interval '1 hour';
  if fails >= 10 then return -1; end if;
  update gift_codes set redeemed_by = auth.uid(), redeemed_at = now()
   where code = upper(trim(coalesce(p_code,''))) and redeemed_by is null returning months into m;
  if m is null then
    insert into gift_attempts(user_id) values (auth.uid());
    delete from gift_attempts where at < now() - interval '1 day';
    return 0;
  end if;
  return m;
end $$;
revoke all on function public.redeem_gift(text) from public, anon;
grant execute on function public.redeem_gift(text) to authenticated;

-- 3) Códigos futuros com pelo menos 12 caracteres.
alter table public.gift_codes drop constraint if exists gift_codes_code_check;
alter table public.gift_codes add constraint gift_codes_code_check check (code ~ '^[A-Z0-9-]{12,24}$');
