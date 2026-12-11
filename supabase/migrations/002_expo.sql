begin;

alter table public.items drop constraint if exists items_type_check;
alter table public.items add constraint items_type_check
  check (type in ('talk', 'content', 'announcement', 'activity', 'sponsor'));
alter table public.items add column if not exists logo_url text;
alter table public.items add column if not exists tier text;
alter table public.items drop constraint if exists items_tier_check;
alter table public.items add constraint items_tier_check
  check (tier in ('main', 'gold', 'partner'));

commit;
