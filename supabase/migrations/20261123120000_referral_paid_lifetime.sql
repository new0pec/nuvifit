-- Convites: só quem já paga a subscrição pode criar o código de convite.
-- Quando 10 pessoas convidadas por alguém estiverem a pagar, quem convidou recebe a app para sempre, com tudo desbloqueado.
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
  -- código de convite: só para quem paga (ou administração), criado uma vez e nunca trocado
  if old.referral_code is not null then
    new.referral_code := old.referral_code;
  elsif new.referral_code is not null
    and old.subscription not in ('active','paused')
    and not exists (select 1 from public.admins a where a.user_id = old.id) then
    new.referral_code := null;
  end if;
  if old.referred_by is not null then new.referred_by := old.referred_by;
  elsif new.referred_by is not null and new.referred_by = new.referral_code then new.referred_by := null;
  end if;
  return new;
end $function$;

create or replace function public.referral_status()
 returns json language sql stable security definer set search_path to 'public' as $$
  with me as (select referral_code from profiles where id = auth.uid())
  select json_build_object(
    'joined', (select count(*) from profiles p, me where me.referral_code is not null and p.referred_by = me.referral_code),
    'paid',   (select count(*) from profiles p, me where me.referral_code is not null and p.referred_by = me.referral_code and p.subscription in ('active','paused')),
    'goal', 10);
$$;
revoke all on function public.referral_status() from public, anon;
grant execute on function public.referral_status() to authenticated;

-- quando uma convidada passa a pagar, verifica se quem a convidou já chegou às 10
create or replace function public.referral_lifetime_check()
 returns trigger language plpgsql security definer set search_path to 'public' as $$
declare inv uuid; n int;
begin
  if new.referred_by is null or new.subscription not in ('active','paused') then return new; end if;
  select id into inv from profiles where referral_code = new.referred_by;
  if inv is null then return new; end if;
  select count(*) into n from profiles where referred_by = new.referred_by and subscription in ('active','paused');
  if n >= 10 then
    update profiles set subscription = 'gift', sub_until = '9999-12-31', billing_plan = null, trial_ends_on = null, pause_until = null,
      addons = coalesce(addons,'{}'::jsonb) || '{"hist": true, "ref_lifetime": true}'::jsonb
     where id = inv and not (subscription = 'gift' and sub_until = '9999-12-31' and coalesce((addons->>'hist')::boolean,false));
  end if;
  return new;
end $$;
revoke all on function public.referral_lifetime_check() from public, anon, authenticated;
drop trigger if exists referral_lifetime on public.profiles;
create trigger referral_lifetime after insert or update of subscription, referred_by on public.profiles
  for each row execute function public.referral_lifetime_check();
