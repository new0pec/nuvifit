-- Códigos vitalícios: email de quem recebe e motivo da atribuição (obrigatórios); registo de envio do email.
alter table public.gift_codes add column if not exists recipient_email text check (recipient_email is null or (length(recipient_email) <= 254 and recipient_email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'));
alter table public.gift_codes add column if not exists reason text check (reason is null or length(reason) <= 300);
alter table public.gift_codes add column if not exists emailed_at timestamptz;
drop function if exists public.admin_create_code(text);
create or replace function public.admin_create_code(p_email text, p_reason text) returns text language plpgsql security definer set search_path = public as $$
declare a text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; b bytea; c text := ''; i int; e text := lower(trim(coalesce(p_email,''))); r text := trim(coalesce(p_reason,''));
begin
  if not is_admin() then raise exception 'forbidden'; end if;
  if e !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' or length(e) > 254 then raise exception 'bad_email'; end if;
  if length(r) < 3 or length(r) > 300 then raise exception 'bad_reason'; end if;
  loop
    b := extensions.gen_random_bytes(16); c := '';
    for i in 0..15 loop c := c || substr(a, (get_byte(b, i) % 32) + 1, 1); if i in (3,7,11) then c := c || '-'; end if; end loop;
    exit when not exists(select 1 from gift_codes where code = c);
  end loop;
  insert into gift_codes(code, months, lifetime, created_by, note, recipient_email, reason) values (c, null, true, auth.uid(), left(e,60), e, r);
  return c;
end $$;
revoke all on function public.admin_create_code(text,text) from public, anon; grant execute on function public.admin_create_code(text,text) to authenticated;
drop function if exists public.admin_list_codes();
create or replace function public.admin_list_codes() returns table(code text, note text, created_at timestamptz, redeemed boolean, redeemed_at timestamptz, recipient_email text, reason text, emailed_at timestamptz) language plpgsql stable security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'forbidden'; end if;
  return query select g.code, g.note, g.created_at, g.redeemed_by is not null, g.redeemed_at, g.recipient_email, g.reason, g.emailed_at from gift_codes g where g.lifetime order by g.created_at desc limit 50;
end $$;
revoke all on function public.admin_list_codes() from public, anon; grant execute on function public.admin_list_codes() to authenticated;
