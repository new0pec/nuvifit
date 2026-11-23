-- Códigos com email de destino só podem ser ativados pela conta com esse email (-2 = código de outro email).
create or replace function public.redeem_gift(p_code text) returns smallint language plpgsql security definer set search_path to 'public' as $function$
declare m smallint; lt boolean; fails int; cur date; me text; c text := upper(trim(coalesce(p_code,'')));
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  select count(*) into fails from gift_attempts where user_id = auth.uid() and at > now() - interval '1 hour';
  if fails >= 10 then return -1; end if;
  select lower(email) into me from auth.users where id = auth.uid();
  update gift_codes set redeemed_by = auth.uid(), redeemed_at = now()
   where code = c and redeemed_by is null and (recipient_email is null or recipient_email = me)
   returning months, lifetime into m, lt;
  if not found then
    insert into gift_attempts(user_id) values (auth.uid());
    delete from gift_attempts where at < now() - interval '1 day';
    if exists(select 1 from gift_codes where code = c and redeemed_by is null and recipient_email is not null) then return -2; end if;
    return 0;
  end if;
  if lt then
    update profiles set subscription='gift', sub_until='9999-12-31', billing_plan=null, trial_ends_on=null, pause_until=null where id = auth.uid();
    return 999;
  end if;
  select greatest(coalesce(sub_until, current_date), current_date) into cur from profiles where id = auth.uid();
  update profiles set sub_until = (cur + make_interval(months => m))::date,
    subscription = case when subscription in ('trial','active') then subscription else 'gift' end
   where id = auth.uid();
  return m;
end $function$;
revoke all on function public.redeem_gift(text) from public, anon; grant execute on function public.redeem_gift(text) to authenticated;
