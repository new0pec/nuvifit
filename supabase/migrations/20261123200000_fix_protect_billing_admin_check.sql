-- Corrige: o trigger lia public.admins com as permissões da utilizadora ("permission denied for table admins"),
-- o que fazia falhar todo o update do perfil (tema, nome, lista de compras…) quando a app enviava referral_code.
create or replace function public.protect_profile_billing() returns trigger language plpgsql set search_path to '' as $function$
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
  if old.referral_code is not null then
    new.referral_code := old.referral_code;
  elsif new.referral_code is not null
    and old.subscription not in ('active','paused')
    and not (old.id = auth.uid() and public.is_admin()) then
    new.referral_code := null;
  end if;
  if old.referred_by is not null then new.referred_by := old.referred_by;
  elsif new.referred_by is not null and new.referred_by = new.referral_code then new.referred_by := null;
  end if;
  return new;
end $function$;
