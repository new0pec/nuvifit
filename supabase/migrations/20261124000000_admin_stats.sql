-- Painel de estatísticas da administração: eventos anónimos de uso + função agregada só para administradores.
create table if not exists public.app_events(
  id bigserial primary key,
  user_id uuid default auth.uid() references auth.users(id) on delete cascade,
  event text not null check (event in ('app_open','workout_start','workout_done','goal_reached','sub_cancel','otp_sent')),
  day date not null default current_date,
  meta jsonb check (meta is null or pg_column_size(meta) < 512),
  created_at timestamptz not null default now()
);
create unique index if not exists app_events_open_once on public.app_events(user_id, day) where event = 'app_open';
create index if not exists app_events_ev_day on public.app_events(event, day);
alter table public.app_events enable row level security;
drop policy if exists app_events_ins_own on public.app_events;
create policy app_events_ins_own on public.app_events for insert to authenticated
  with check (user_id = auth.uid() and event in ('app_open','workout_start','workout_done','goal_reached','sub_cancel'));
drop policy if exists app_events_ins_otp on public.app_events;
create policy app_events_ins_otp on public.app_events for insert to anon, authenticated
  with check (user_id is null and event = 'otp_sent' and meta is null);
revoke all on public.app_events from anon, authenticated;
grant insert (user_id, event, day, meta) on public.app_events to authenticated;
grant insert (event) on public.app_events to anon;
grant usage on sequence public.app_events_id_seq to anon, authenticated;

create or replace function public.admin_stats() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare r jsonb := '{}'::jsonb; d date := current_date; m0 date := date_trunc('month', current_date)::date;
begin
  if not is_admin() then raise exception 'forbidden'; end if;

  -- Utilizadoras
  r := r || jsonb_build_object('users', (select jsonb_build_object(
      'total', count(*),
      'today', count(*) filter (where created_at::date = d),
      'week', count(*) filter (where created_at >= d - 6),
      'month', count(*) filter (where created_at >= m0),
      'per_day', (select jsonb_agg(jsonb_build_array(g::date, (select count(*) from auth.users u2 where u2.created_at::date = g::date)) order by g)
                  from generate_series(d - 29, d, '1 day') g)
    ) from auth.users));
  r := r || jsonb_build_object('active', (
    with a as (
      select user_id, day from app_events where event = 'app_open' and user_id is not null
      union all select user_id, created_at::date from meal_logs
      union all select user_id, created_at::date from plate_logs
      union all select user_id, created_at::date from weight_entries
      union all select user_id, completed_at::date from workout_sessions)
    select jsonb_build_object('d1', count(distinct user_id) filter (where day = d),
                              'd7', count(distinct user_id) filter (where day >= d - 6),
                              'd30', count(distinct user_id) filter (where day >= d - 29)) from a));
  r := r || jsonb_build_object('dist', jsonb_build_object(
    'goal', (select coalesce(jsonb_object_agg(k, n), '{}') from (select coalesce(goal,'?') k, count(*) n from profiles group by 1) x),
    'level', (select coalesce(jsonb_object_agg(k, n), '{}') from (select coalesce(level,'?') k, count(*) n from profiles group by 1) x),
    'place', (select coalesce(jsonb_object_agg(k, n), '{}') from (select coalesce(place,'?') k, count(*) n from profiles group by 1) x),
    'days', (select coalesce(jsonb_object_agg(k, n), '{}') from (select coalesce(days::text,'?') k, count(*) n from profiles group by 1) x),
    'lang', (select coalesce(jsonb_object_agg(k, n), '{}') from (select coalesce(lang,'?') k, count(*) n from profiles group by 1) x),
    'theme', (select coalesce(jsonb_object_agg(k, n), '{}') from (select coalesce(color_theme,'aveia') k, count(*) n from profiles group by 1) x)));

  -- Subscrições e receitas
  r := r || jsonb_build_object('subs', (select jsonb_build_object(
      'free', count(*) filter (where coalesce(subscription,'free') in ('free','none') or (subscription='gift' and sub_until < d)),
      'trial', count(*) filter (where subscription = 'trial'),
      'monthly', count(*) filter (where subscription = 'active' and billing_plan = 'mensal'),
      'yearly', count(*) filter (where subscription = 'active' and coalesce(billing_plan,'anual') = 'anual'),
      'paused', count(*) filter (where subscription = 'paused'),
      'gift', count(*) filter (where subscription = 'gift' and sub_until >= d and sub_until < '9999-01-01'),
      'lifetime', count(*) filter (where subscription = 'gift' and sub_until >= '9999-01-01'),
      'paying', count(*) filter (where subscription in ('active','paused')),
      'mrr', round(coalesce(sum(case when subscription = 'active' and billing_plan = 'mensal' then coalesce(price_eur, 5.99)
                                     when subscription = 'active' then coalesce(price_eur, 19.99) / 12 end), 0), 2),
      'hist', count(*) filter (where coalesce((addons->>'hist')::boolean, false) and not exists (select 1 from admins a where a.user_id = profiles.id)),
      'cancels_month', (select count(*) from app_events where event = 'sub_cancel' and day >= m0),
      'cancels_total', (select count(*) from app_events where event = 'sub_cancel')
    ) from profiles));

  -- Convites e códigos
  r := r || jsonb_build_object('ref', jsonb_build_object(
    'inviters', (select count(*) from profiles p where exists (select 1 from profiles q where q.referred_by = p.referral_code)),
    'with_code', (select count(*) from profiles where referral_code is not null),
    'joined', (select count(*) from profiles where referred_by is not null),
    'joined_paying', (select count(*) from profiles where referred_by is not null and subscription in ('active','paused')),
    'lifetime', (select count(*) from profiles where coalesce((addons->>'ref_lifetime')::boolean, false)),
    'top', (select coalesce(jsonb_agg(t order by t.paid desc, t.joined desc), '[]') from (
        select p.referral_code code, count(q.*) joined, count(q.*) filter (where q.subscription in ('active','paused')) paid
        from profiles p join profiles q on q.referred_by = p.referral_code group by 1 order by 3 desc, 2 desc limit 10) t)));
  r := r || jsonb_build_object('codes', (select jsonb_build_object(
      'life_created', count(*) filter (where lifetime),
      'life_emailed', count(*) filter (where lifetime and emailed_at is not null),
      'life_redeemed', count(*) filter (where lifetime and redeemed_by is not null),
      'gift_created', count(*) filter (where not coalesce(lifetime,false)),
      'gift_redeemed', count(*) filter (where not coalesce(lifetime,false) and redeemed_by is not null)
    ) from gift_codes));

  -- Treino
  r := r || jsonb_build_object('workouts', jsonb_build_object(
    'today', (select count(*) from workout_sessions where session_date = d),
    'week', (select count(*) from workout_sessions where session_date >= d - 6),
    'total', (select count(*) from workout_sessions),
    'floor', (select count(*) from workout_sessions where routine = 'floor'),
    'starts', (select count(*) from app_events where event = 'workout_start'),
    'dones', (select count(*) from app_events where event = 'workout_done'),
    'top', (select coalesce(jsonb_agg(jsonb_build_array(k, n) order by n desc), '[]') from (
        select meta->>'name' k, count(*) n from app_events where event = 'workout_done' and meta ? 'name' group by 1 order by 2 desc limit 30) x)));

  -- Alimentação
  r := r || jsonb_build_object('food', jsonb_build_object(
    'recipes', (select coalesce(jsonb_object_agg(recipe_id, n), '{}') from (select recipe_id, count(*) n from meal_logs group by 1) x),
    'recipes_30', (select coalesce(jsonb_object_agg(recipe_id, n), '{}') from (select recipe_id, count(*) n from meal_logs where log_date >= d - 29 group by 1) x),
    'plates_meal', (select coalesce(jsonb_object_agg(k, n), '{}') from (select coalesce(meal,'?') k, count(*) n from plate_logs where log_date >= d - 29 group by 1) x),
    'logs_today', (select count(*) from meal_logs where log_date = d) + (select count(*) from plate_logs where log_date = d),
    'allergies', (select coalesce(jsonb_object_agg(k, n), '{}') from (select a k, count(*) n from food_preferences, unnest(coalesce(allergies,'{}'::text[]) || coalesce(dislikes,'{}'::text[])) a group by 1) x),
    'prefs_users', (select count(*) from profiles),
    'plan_users', (select count(*) from profiles where meal_plan is not null),
    'shop_users', (select count(*) from profiles where shopping is not null and jsonb_typeof(shopping->'items') = 'array' and jsonb_array_length(shopping->'items') > 0)));

  -- Progresso
  r := r || jsonb_build_object('progress', (
    with w as (select user_id, count(*) n, count(distinct date_trunc('week', entry_date)) filter (where entry_date >= d - 27) wk,
                      (array_agg(weight_kg order by entry_date))[1] f, (array_agg(weight_kg order by entry_date desc))[1] l
               from weight_entries group by 1)
    select jsonb_build_object(
      'loggers', count(*),
      'regular', count(*) filter (where wk >= 3),
      'avg_change', (select coalesce(jsonb_object_agg(g, v), '{}') from (select coalesce(p.goal,'?') g, round(avg(w2.l - w2.f), 1) v, count(*) c
                     from w w2 join profiles p on p.id = w2.user_id where w2.n >= 2 group by 1) z),
      'reached', (select count(*) from w w3 join profiles p on p.id = w3.user_id where w3.n >= 2 and p.target_weight_kg is not null
                  and ((w3.f > p.target_weight_kg and w3.l <= p.target_weight_kg) or (w3.f < p.target_weight_kg and w3.l >= p.target_weight_kg))),
      'celebrated', (select count(distinct user_id) from app_events where event = 'goal_reached')) from w));

  -- Saúde da app
  r := r || jsonb_build_object('health', jsonb_build_object(
    'otp_month', (select count(*) from app_events where event = 'otp_sent' and day >= m0),
    'otp_today', (select count(*) from app_events where event = 'otp_sent' and day = d),
    'gift_mail_month', (select count(*) from gift_codes where emailed_at >= m0),
    'gift_mail_today', (select count(*) from gift_codes where emailed_at::date = d),
    'push', (select count(*) from push_subscriptions),
    'push_users', (select count(distinct user_id) from push_subscriptions),
    'events_since', (select min(day) from app_events)));
  r := r || jsonb_build_object('generated_at', now());
  return r;
end $$;
revoke all on function public.admin_stats() from public, anon; grant execute on function public.admin_stats() to authenticated;
