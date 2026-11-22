alter table public.profiles add column if not exists color_theme text not null default 'aveia';
alter table public.profiles drop constraint if exists profiles_color_theme_check;
alter table public.profiles add constraint profiles_color_theme_check check (color_theme in ('aveia','teal','pink','green','sand','indigo'));
