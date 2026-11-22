-- Aplicada via MCP: administradores e códigos vitalícios; resgate aplica o Premium na conta no servidor.
create table if not exists public.admins(user_id uuid primary key references auth.users(id) on delete cascade, created_at timestamptz not null default now());
alter table public.admins enable row level security;
revoke all on public.admins from anon, authenticated;
insert into public.admins(user_id) select id from auth.users where lower(email)='armandojsampaio@gmail.com' on conflict do nothing;
create or replace function public.is_admin() returns boolean language sql stable security definer set search_path = public as $$ select exists(select 1 from admins where user_id = auth.uid()); $$;
revoke all on function public.is_admin() from public, anon; grant execute on function public.is_admin() to authenticated;
alter table public.gift_codes alter column months drop not null;
alter table public.gift_codes drop constraint if exists gift_codes_months_check;
alter table public.gift_codes add column if not exists lifetime boolean not null default false;
alter table public.gift_codes add column if not exists created_by uuid references auth.users(id) on delete set null;
alter table public.gift_codes add column if not exists note text check (note is null or length(note) <= 60);
alter table public.gift_codes add constraint gift_codes_months_check check ((lifetime and months is null) or (not lifetime and months between 1 and 24));
create or replace function public.admin_create_code(p_note text default null) returns text language plpgsql security definer set search_path = public as $$
declare a text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; b bytea; c text := ''; i int;
begin
  if not is_admin() then raise exception 'forbidden'; end if;
  loop
    b := extensions.gen_random_bytes(16); c := '';
    for i in 0..15 loop c := c || substr(a, (get_byte(b, i) % 32) + 1, 1); if i in (3,7,11) then c := c || '-'; end if; end loop;
    exit when not exists(select 1 from gift_codes where code = c);
  end loop;
  insert into gift_codes(code, months, lifetime, created_by, note) values (c, null, true, auth.uid(), nullif(trim(p_note),''));
  return c;
end $$;
revoke all on function public.admin_create_code(text) from public, anon; grant execute on function public.admin_create_code(text) to authenticated;
create or replace function public.admin_list_codes() returns table(code text, note text, created_at timestamptz, redeemed boolean, redeemed_at timestamptz) language plpgsql stable security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'forbidden'; end if;
  return query select g.code, g.note, g.created_at, g.redeemed_by is not null, g.redeemed_at from gift_codes g where g.lifetime order by g.created_at desc limit 50;
end $$;
revoke all on function public.admin_list_codes() from public, anon; grant execute on function public.admin_list_codes() to authenticated;
create or replace function public.redeem_gift(p_code text) returns smallint language plpgsql security definer set search_path = public as $$
declare m smallint; lt boolean; fails int; cur date;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  select count(*) into fails from gift_attempts where user_id = auth.uid() and at > now() - interval '1 hour';
  if fails >= 10 then return -1; end if;
  update gift_codes set redeemed_by = auth.uid(), redeemed_at = now() where code = upper(trim(coalesce(p_code,''))) and redeemed_by is null returning months, lifetime into m, lt;
  if not found then insert into gift_attempts(user_id) values (auth.uid()); delete from gift_attempts where at < now() - interval '1 day'; return 0; end if;
  if lt then update profiles set subscription='gift', sub_until='9999-12-31', billing_plan=null, trial_ends_on=null, pause_until=null where id = auth.uid(); return 999; end if;
  select greatest(coalesce(sub_until, current_date), current_date) into cur from profiles where id = auth.uid();
  update profiles set sub_until = (cur + make_interval(months => m))::date, subscription = case when subscription in ('trial','active') then subscription else 'gift' end where id = auth.uid();
  return m;
end $$;
revoke all on function public.redeem_gift(text) from public, anon; grant execute on function public.redeem_gift(text) to authenticated;
