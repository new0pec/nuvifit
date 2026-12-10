-- 1) Remove a assinatura antiga de admin_create_code(text) que ficou órfã
drop function if exists public.admin_create_code(text);

-- 2) Índices em falta para performance em referrals e limpeza de tentativas
create index if not exists profiles_referred_by_idx on public.profiles (referred_by) where referred_by is not null;
create index if not exists gift_attempts_at_idx on public.gift_attempts (at);

-- 3) Corrige redeem_gift:
--    - comparação case-insensitive em recipient_email
--    - impede resgate de código mensal por contas que já são vitalícias (devolve -3)
create or replace function public.redeem_gift(p_code text)
returns smallint language plpgsql security definer set search_path to 'public' as $function$
declare
  m smallint;
  lt boolean;
  fails int;
  cur date;
  me text;
  is_already_lt boolean;
  c text := upper(trim(coalesce(p_code, '')));
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;

  select count(*) into fails
    from gift_attempts
   where user_id = auth.uid() and at > now() - interval '1 hour';
  if fails >= 5 then return -1; end if;

  select (subscription = 'gift' and sub_until >= '9999-01-01') into is_already_lt
    from profiles where id = auth.uid();

  select lower(email) into me from auth.users where id = auth.uid();

  -- Verifica se a conta já é vitalícia antes de consumir um código mensal
  if coalesce(is_already_lt, false) then
    if exists (
      select 1 from gift_codes
       where code = c and redeemed_by is null
         and (recipient_email is null or lower(recipient_email) = me)
         and not coalesce(lifetime, false)
    ) then
      return -3;
    end if;
  end if;

  update gift_codes
     set redeemed_by = auth.uid(), redeemed_at = now()
   where code = c
     and redeemed_by is null
     and (recipient_email is null or lower(recipient_email) = me)
   returning months, lifetime into m, lt;

  if not found then
    insert into gift_attempts(user_id) values (auth.uid());
    delete from gift_attempts where at < now() - interval '1 day';
    if exists (
      select 1 from gift_codes
       where code = c and redeemed_by is null and recipient_email is not null
    ) then
      return -2;
    end if;
    return 0;
  end if;

  if lt then
    update profiles
       set subscription = 'gift', sub_until = '9999-12-31',
           billing_plan = null, trial_ends_on = null, pause_until = null
     where id = auth.uid();
    return 999;
  end if;

  select greatest(coalesce(sub_until, current_date), current_date)
    into cur from profiles where id = auth.uid();

  update profiles
     set sub_until = (cur + make_interval(months => m))::date,
         subscription = case when subscription in ('trial', 'active') then subscription else 'gift' end
   where id = auth.uid();

  return m;
end $function$;

revoke all on function public.redeem_gift(text) from public, anon;
grant execute on function public.redeem_gift(text) to authenticated;
