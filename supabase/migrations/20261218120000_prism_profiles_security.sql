alter table public.prism_profiles
  add column if not exists presence text not null default 'online',
  add column if not exists status_note text not null default '',
  add column if not exists avatar_gradient integer not null default 0;
alter table public.prism_profiles drop constraint if exists prism_profiles_username_check;
alter table public.prism_profiles add constraint prism_profiles_username_check
  check(username=lower(username) and username ~ '^[a-z0-9._/]{3,24}$');
alter table public.prism_profiles drop constraint if exists prism_profiles_presence_check;
alter table public.prism_profiles add constraint prism_profiles_presence_check
  check(presence in ('online','away','focus','invisible'));
alter table public.prism_profiles drop constraint if exists prism_profiles_status_note_check;
alter table public.prism_profiles add constraint prism_profiles_status_note_check
  check(char_length(status_note)<=40);
alter table public.prism_profiles drop constraint if exists prism_profiles_avatar_gradient_check;
alter table public.prism_profiles add constraint prism_profiles_avatar_gradient_check
  check(avatar_gradient between 0 and 5);
alter table public.prism_profiles drop constraint if exists prism_profiles_bio_check;
alter table public.prism_profiles add constraint prism_profiles_bio_check
  check(char_length(bio)<=140);
alter table public.prism_account_settings
  add column if not exists new_signin_alerts boolean not null default true;
