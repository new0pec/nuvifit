-- Verifica se um código de convite existe (para o campo «Tenho um código»); não revela a quem pertence.
create or replace function public.referral_exists(p_code text) returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from profiles where referral_code = upper(trim(coalesce(p_code,''))) and id <> auth.uid());
$$;
revoke all on function public.referral_exists(text) from public, anon; grant execute on function public.referral_exists(text) to authenticated;
