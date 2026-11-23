-- compras à parte (ex.: histórico de refeições, 3,00 €): coluna addons, protegida para só o servidor a alterar
alter table public.profiles add column if not exists addons jsonb not null default '{}'::jsonb;
create or replace function public.protect_profile_billing()
 returns trigger language plpgsql set search_path to '' as $function$
begin
  if coalesce(auth.role(), '') = 'service_role' or current_user in ('postgres','supabase_admin') then
    return new;
  end if;
  new.subscription := old.subscription;
  new.billing_plan := old.billing_plan;
  new.trial_ends_on := old.trial_ends_on;
  new.sub_until := old.sub_until;
  new.pause_until := old.pause_until;
  new.sub_promo := old.sub_promo;
  new.price_eur := old.price_eur;
  new.half_until := old.half_until;
  new.addons := old.addons;
  if old.referral_code is not null then new.referral_code := old.referral_code; end if;
  if old.referred_by is not null then new.referred_by := old.referred_by;
  elsif new.referred_by is not null and new.referred_by = new.referral_code then new.referred_by := null;
  end if;
  return new;
end $function$;
