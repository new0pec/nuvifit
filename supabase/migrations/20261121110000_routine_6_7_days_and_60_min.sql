-- Rotina: 6 e 7 dias por semana e treinos de 1 h
alter table public.profiles drop constraint profiles_days_check;
alter table public.profiles add constraint profiles_days_check check (days between 3 and 7);
alter table public.profiles drop constraint profiles_minutes_check;
alter table public.profiles add constraint profiles_minutes_check check (minutes in (15,20,30,45,60));
