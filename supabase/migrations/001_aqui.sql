begin;

-- This initial migration is intentionally repeatable for the empty hackathon project.
drop table if exists public.raffle_entries, public.swag, public.raffles,
  public.items, public.members, public.events, public.series_admins, public.series cascade;

create table public.series (
  id uuid primary key default gen_random_uuid(), name text not null,
  organizer_code text not null default encode(extensions.gen_random_bytes(24), 'hex'),
  created_by uuid references auth.users(id), created_at timestamptz not null default now()
);
create table public.series_admins (
  series_id uuid references public.series(id) on delete cascade,
  user_id uuid references auth.users(id) on delete cascade,
  primary key(series_id, user_id)
);
create table public.events (
  id uuid primary key default gen_random_uuid(),
  series_id uuid references public.series(id) on delete cascade,
  city text not null, name text not null,
  join_code text not null unique default upper(encode(extensions.gen_random_bytes(4), 'hex')) check (join_code = upper(join_code)),
  organizer_code text not null default encode(extensions.gen_random_bytes(24), 'hex'),
  created_by uuid references auth.users(id), created_at timestamptz not null default now()
);
create table public.members (
  event_id uuid references public.events(id) on delete cascade,
  user_id uuid default auth.uid() references auth.users(id) on delete cascade,
  display_name text not null check (length(trim(display_name)) > 0),
  role text not null default 'participant' check (role in ('participant','organizer')),
  joined_at timestamptz not null default now(), primary key(event_id,user_id)
);
create table public.items (
  id uuid primary key default gen_random_uuid(),
  event_id uuid references public.events(id) on delete cascade,
  series_id uuid references public.series(id) on delete cascade,
  type text not null check (type in ('talk','content','announcement','activity')),
  title text not null, body text, speaker text, starts_at text, url text,
  created_at timestamptz not null default now(),
  check ((event_id is null) <> (series_id is null))
);
create table public.raffles (
  id uuid primary key default gen_random_uuid(), event_id uuid not null references public.events(id) on delete cascade,
  prize text not null, status text not null default 'open' check (status in ('open','drawn')),
  winner_user_id uuid references auth.users(id), winner_name text, drawn_at timestamptz,
  created_at timestamptz not null default now()
);
create table public.raffle_entries (
  raffle_id uuid references public.raffles(id) on delete cascade,
  user_id uuid references auth.users(id) on delete cascade, display_name text not null,
  created_at timestamptz not null default now(), primary key(raffle_id,user_id)
);
create table public.swag (
  id uuid primary key default gen_random_uuid(), event_id uuid not null references public.events(id) on delete cascade,
  label text not null, digital_code text, reserved_for uuid references auth.users(id), reserved_name text,
  pickup_code text not null unique default upper(encode(extensions.gen_random_bytes(3),'hex'))
    check (length(pickup_code) = 6 and pickup_code = upper(pickup_code)),
  picked_up_at timestamptz, created_at timestamptz not null default now()
);
create unique index swag_one_per_label on public.swag(event_id,label,reserved_for) where reserved_for is not null;
create index members_user on public.members(user_id);
create index events_series on public.events(series_id);
create index items_event on public.items(event_id);
create index items_series on public.items(series_id);
create index raffles_event on public.raffles(event_id);
create index swag_event on public.swag(event_id);

create or replace function public.is_series_admin(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (exists(select 1 from series where id=s and created_by=auth.uid())
    or exists(select 1 from series_admins where series_id=s and user_id=auth.uid()));
$$;
create or replace function public.is_organizer(e uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (exists(select 1 from members where event_id=e and user_id=auth.uid() and role='organizer')
    or exists(select 1 from events where id=e and (created_by=auth.uid() or is_series_admin(series_id))));
$$;
create or replace function public.is_member(e uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists(select 1 from members where event_id=e and user_id=auth.uid()) or is_organizer(e);
$$;
create or replace function public.in_series(s uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select is_series_admin(s) or exists(select 1 from events e join members m on m.event_id=e.id
    where e.series_id=s and m.user_id=auth.uid());
$$;

alter table public.series enable row level security;
alter table public.series_admins enable row level security;
alter table public.events enable row level security;
alter table public.members enable row level security;
alter table public.items enable row level security;
alter table public.raffles enable row level security;
alter table public.raffle_entries enable row level security;
alter table public.swag enable row level security;
create policy series_read on public.series for select using (true);
create policy events_read on public.events for select using (true);
create policy admins_read on public.series_admins for select using (user_id=auth.uid());
create policy members_read on public.members for select using (is_member(event_id));
create policy items_read on public.items for select using (is_member(event_id) or in_series(series_id));
create policy items_insert on public.items for insert with check (is_organizer(event_id) or is_series_admin(series_id));
create policy items_delete on public.items for delete using (is_organizer(event_id) or is_series_admin(series_id));
create policy raffles_read on public.raffles for select using (is_member(event_id));
create policy raffles_insert on public.raffles for insert with check (is_organizer(event_id));
create policy raffles_update on public.raffles for update using (is_organizer(event_id)) with check (is_organizer(event_id));
create policy entries_read on public.raffle_entries for select using (exists(select 1 from raffles r where r.id=raffle_id and is_member(r.event_id)));
create policy swag_read on public.swag for select using (reserved_for=auth.uid() or is_organizer(event_id));
create policy swag_delete on public.swag for delete using (is_organizer(event_id));

revoke all on public.series, public.events, public.series_admins, public.members, public.items, public.raffles, public.raffle_entries, public.swag from anon, authenticated;
grant select (id,name,created_by,created_at) on public.series to anon, authenticated;
grant select (id,series_id,city,name,join_code,created_by,created_at) on public.events to anon, authenticated;
grant select on public.series_admins, public.members, public.items, public.raffles, public.raffle_entries, public.swag to anon, authenticated;
grant insert, delete on public.items to authenticated;
grant insert, update on public.raffles to authenticated;
grant delete on public.swag to authenticated;

create or replace function public.join_event(p_code text, p_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare eid uuid;
begin
  if auth.uid() is null then raise exception 'Inicia sesión'; end if;
  if p_name is null or trim(p_name)='' then raise exception 'Escribe tu nombre'; end if;
  select id into eid from events where join_code=upper(trim(p_code));
  if eid is null then raise exception 'Código no válido'; end if;
  insert into members(event_id,user_id,display_name) values(eid,auth.uid(),trim(p_name))
    on conflict(event_id,user_id) do update set display_name=excluded.display_name;
  return eid;
end $$;
create or replace function public.become_organizer(p_event uuid,p_code text,p_name text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Inicia sesión'; end if;
  if not exists(select 1 from events where id=p_event and organizer_code=p_code) then raise exception 'Código no válido'; end if;
  if p_name is null or trim(p_name)='' then raise exception 'Escribe tu nombre'; end if;
  insert into members(event_id,user_id,display_name,role) values(p_event,auth.uid(),trim(p_name),'organizer')
    on conflict(event_id,user_id) do update set display_name=excluded.display_name,role='organizer';
  return true;
end $$;
create or replace function public.become_series_admin(p_series uuid,p_code text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Inicia sesión'; end if;
  if not exists(select 1 from series where id=p_series and organizer_code=p_code) then raise exception 'Código no válido'; end if;
  insert into series_admins values(p_series,auth.uid()) on conflict do nothing;
  return true;
end $$;
create or replace function public.create_event(p_city text,p_name text,p_series uuid,p_display text) returns uuid
language plpgsql security definer set search_path = public as $$
declare eid uuid;
begin
  if auth.uid() is null then raise exception 'Inicia sesión'; end if;
  if coalesce(trim(p_city),'')='' or coalesce(trim(p_name),'')='' or coalesce(trim(p_display),'')='' then raise exception 'Completa ciudad, evento y nombre'; end if;
  if p_series is not null and not exists(select 1 from series where id=p_series) then raise exception 'Serie no válida'; end if;
  insert into events(city,name,series_id,created_by) values(trim(p_city),trim(p_name),p_series,auth.uid()) returning id into eid;
  insert into members(event_id,user_id,display_name,role) values(eid,auth.uid(),trim(p_display),'organizer');
  return eid;
end $$;
create or replace function public.organizer_code(p_event uuid) returns text
language plpgsql security definer set search_path = public as $$
begin
  if not is_organizer(p_event) then raise exception 'Solo organizadores'; end if;
  return (select e.organizer_code from events e where id=p_event);
end $$;
create or replace function public.enter_raffle(p_raffle uuid) returns boolean
language plpgsql security definer set search_path = public as $$
declare r raffles; n text;
begin
  select * into r from raffles where id=p_raffle for update;
  if r.id is null or not is_member(r.event_id) then raise exception 'Debes unirte al evento'; end if;
  if r.status<>'open' then raise exception 'El sorteo ya terminó'; end if;
  select display_name into n from members where event_id=r.event_id and user_id=auth.uid();
  if n is null then raise exception 'Debes unirte al evento'; end if;
  insert into raffle_entries(raffle_id,user_id,display_name) values(p_raffle,auth.uid(),n) on conflict do nothing;
  return true;
end $$;
create or replace function public.draw_raffle(p_raffle uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r raffles; w raffle_entries;
begin
  select * into r from raffles where id=p_raffle for update;
  if r.id is null or not is_organizer(r.event_id) then raise exception 'Solo organizadores'; end if;
  if r.status<>'open' then raise exception 'El sorteo ya terminó'; end if;
  select * into w from raffle_entries where raffle_id=p_raffle order by random() limit 1;
  if w.user_id is null then raise exception 'No hay participantes'; end if;
  update raffles set status='drawn',winner_user_id=w.user_id,winner_name=w.display_name,drawn_at=now() where id=p_raffle;
  return jsonb_build_object('winner_name',w.display_name,'winner_user_id',w.user_id,'prize',r.prize);
end $$;
create or replace function public.add_swag(p_event uuid,p_label text,p_qty int,p_codes text) returns int
language plpgsql security definer set search_path = public as $$
declare codes text[]; c text; n int:=0; i int;
begin
  if not is_organizer(p_event) then raise exception 'Solo organizadores'; end if;
  if coalesce(trim(p_label),'')='' then raise exception 'Escribe una etiqueta'; end if;
  select array_agg(trim(line)) into codes from regexp_split_to_table(coalesce(p_codes,''), E'\r?\n') line where trim(line)<>'';
  if coalesce(array_length(codes,1),0)>0 then
    foreach c in array codes loop
      loop
        begin
          insert into swag(event_id,label,digital_code) values(p_event,trim(p_label),c); exit;
        exception when unique_violation then null; end;
      end loop;
      n:=n+1;
    end loop;
  else
    if p_qty is null or p_qty<1 then raise exception 'Cantidad no válida'; end if;
    for i in 1..p_qty loop
      loop
        begin
          insert into swag(event_id,label) values(p_event,trim(p_label)); exit;
        exception when unique_violation then null; end;
      end loop;
      n:=n+1;
    end loop;
  end if;
  return n;
end $$;
create or replace function public.swag_available(p_event uuid) returns table(label text,available int,total int)
language plpgsql security definer set search_path = public as $$
begin
  if not is_member(p_event) then raise exception 'Debes unirte al evento'; end if;
  return query select s.label,count(*) filter(where s.reserved_for is null)::int,count(*)::int from swag s where s.event_id=p_event group by s.label order by s.label;
end $$;
create or replace function public.claim_swag(p_event uuid,p_label text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s swag; n text;
begin
  if not is_member(p_event) then raise exception 'Debes unirte al evento'; end if;
  select display_name into n from members where event_id=p_event and user_id=auth.uid();
  if n is null then raise exception 'Debes unirte al evento'; end if;
  -- Serialize requests from the same attendee while different attendees use SKIP LOCKED.
  perform pg_advisory_xact_lock(hashtextextended(p_event::text || auth.uid()::text || p_label,0));
  if exists(select 1 from swag where event_id=p_event and label=p_label and reserved_for=auth.uid()) then raise exception 'Ya reservaste este artículo'; end if;
  select * into s from swag where event_id=p_event and label=p_label and reserved_for is null order by created_at,id limit 1 for update skip locked;
  if s.id is null then raise exception 'Agotado'; end if;
  update swag set reserved_for=auth.uid(),reserved_name=n where id=s.id returning * into s;
  return to_jsonb(s);
end $$;
create or replace function public.mark_picked_up(p_event uuid,p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s swag;
begin
  if not is_organizer(p_event) then raise exception 'Solo organizadores'; end if;
  select * into s from swag where event_id=p_event and pickup_code=upper(trim(p_code)) for update;
  if s.id is null then raise exception 'Código no válido'; end if;
  if s.reserved_for is null then raise exception 'No está reservado'; end if;
  if s.picked_up_at is not null then raise exception 'Ya fue entregado a las %',to_char(s.picked_up_at at time zone 'America/El_Salvador','HH24:MI'); end if;
  update swag set picked_up_at=now() where id=s.id;
  return jsonb_build_object('label',s.label,'name',s.reserved_name);
end $$;
create or replace function public.release_unclaimed(p_event uuid) returns int
language plpgsql security definer set search_path = public as $$
declare s swag; n int:=0; new_code text;
begin
  if not is_organizer(p_event) then raise exception 'Solo organizadores'; end if;
  for s in select * from swag where event_id=p_event and reserved_for is not null and picked_up_at is null for update loop
    loop
      new_code:=upper(encode(extensions.gen_random_bytes(3),'hex'));
      if new_code=s.pickup_code then continue; end if;
      begin
        update swag set reserved_for=null,reserved_name=null,pickup_code=new_code where id=s.id; exit;
      exception when unique_violation then null; end;
    end loop;
    n:=n+1;
  end loop;
  return n;
end $$;
create or replace function public.series_counts(p_series uuid) returns table(event_id uuid,city text,join_code text,members bigint)
language sql security definer set search_path = public as $$
  select e.id,e.city,e.join_code,count(m.user_id) from events e left join members m on m.event_id=e.id
  where e.series_id=p_series group by e.id,e.city,e.join_code order by e.city;
$$;

-- Explicitly limit RPC execution; public readers may use only the helpers and counts.
do $$
declare f record;
begin
  for f in select p.oid::regprocedure signature from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname in ('is_member','is_organizer','is_series_admin','in_series','join_event','become_organizer','become_series_admin','create_event','organizer_code','enter_raffle','draw_raffle','add_swag','swag_available','claim_swag','mark_picked_up','release_unclaimed','series_counts') loop
    execute format('revoke all on function %s from public, anon, authenticated',f.signature);
    execute format('grant execute on function %s to authenticated',f.signature);
  end loop;
end $$;
grant execute on function public.is_member(uuid),public.is_organizer(uuid),public.is_series_admin(uuid),public.in_series(uuid),public.series_counts(uuid) to anon;

do $$ begin
  if not exists(select 1 from pg_publication where pubname='supabase_realtime') then
    create publication supabase_realtime;
  end if;
end $$;
alter publication supabase_realtime add table public.items,public.raffles,public.raffle_entries,public.swag,public.members;

insert into public.series(id,name) values('00000000-0000-0000-0000-0000000b0d10','Supabase Builder Day · 10 dic 2026');
insert into public.events(series_id,city,name,join_code)
select '00000000-0000-0000-0000-0000000b0d10'::uuid,city,'Builder Day '||city,code
from (values ('Seoul','SEL'),('Singapore','SIN'),('Peshawar','PEW'),('Nouakchott','NKC'),('London','LON'),('Rosario','ROS'),('Santiago','SCL'),('Manta','MEC'),('New York City','NYC'),('Toronto','YTO'),('San Salvador','SAL'),('Austin','AUS'),('Mexico City','MEX'),('San Francisco','SFO')) as cities(city,code);
notify pgrst, 'reload schema';
commit;
