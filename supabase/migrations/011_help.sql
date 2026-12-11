begin;
create table public.help_requests (
 id uuid primary key default gen_random_uuid(),
 event_id uuid not null references public.events(id) on delete cascade,
 spot_code text not null,
 user_id uuid not null default auth.uid(),
 display_name text not null,
 topic text not null check (length(btrim(topic)) between 1 and 280 and topic !~ E'[\n\r]'),
 status text not null default 'waiting' check (status in ('waiting','helping','done')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 foreign key (event_id,spot_code) references public.venue_spots(event_id,code)
);
create unique index help_requests_one_active on public.help_requests(event_id,user_id) where status <> 'done';
create index help_requests_queue on public.help_requests(event_id,created_at,id) where status='waiting';
alter table public.help_requests enable row level security;
create policy help_requests_read on public.help_requests for select to authenticated using ((user_id=auth.uid() and public.is_member(event_id)) or public.is_organizer(event_id));
create policy help_requests_insert on public.help_requests for insert to authenticated with check (user_id=auth.uid() and public.is_member(event_id));
create policy help_requests_update on public.help_requests for update to authenticated using (public.is_organizer(event_id)) with check (public.is_organizer(event_id));
revoke all on public.help_requests from public,anon,authenticated;
grant select on public.help_requests to authenticated;
grant insert(event_id,spot_code,display_name,topic) on public.help_requests to authenticated;
grant update(status) on public.help_requests to authenticated;

-- Only a revision is shared: participants never receive other people's requests.
create table public.help_queue_changes (
 event_id uuid primary key references public.events(id) on delete cascade,
 revision bigint not null default 1
);
alter table public.help_queue_changes enable row level security;
create policy help_queue_changes_read on public.help_queue_changes for select to authenticated using (public.is_member(event_id) or public.is_organizer(event_id));
revoke all on public.help_queue_changes from public,anon,authenticated;
grant select on public.help_queue_changes to authenticated;
create function public.help_request_timestamp() returns trigger language plpgsql set search_path=public as $$
begin new.updated_at=now(); return new; end $$;
create trigger help_request_timestamp before update on public.help_requests for each row execute function public.help_request_timestamp();
create function public.help_queue_changed() returns trigger language plpgsql security definer set search_path=public as $$
begin
 insert into public.help_queue_changes(event_id) values(new.event_id)
 on conflict(event_id) do update set revision=help_queue_changes.revision+1;
 return new;
end $$;
create trigger help_queue_changed after insert or update on public.help_requests for each row execute function public.help_queue_changed();
create function public.help_queue_position(p_event uuid) returns jsonb language plpgsql stable security definer set search_path=public as $$
declare position bigint; waiting bigint;
begin
 if auth.uid() is null or not (public.is_member(p_event) or public.is_organizer(p_event)) then raise exception 'Debes unirte al evento'; end if;
 select count(*) into waiting from public.help_requests where event_id=p_event and status='waiting';
 select count(*) into position from public.help_requests q
 where q.event_id=p_event and q.status='waiting' and exists (
 select 1 from public.help_requests mine where mine.event_id=p_event and mine.user_id=auth.uid() and mine.status='waiting' and (q.created_at,q.id)<=(mine.created_at,mine.id));
 return jsonb_build_object('waiting',waiting,'position',position);
end $$;
revoke all on function public.help_request_timestamp(),public.help_queue_changed(),public.help_queue_position(uuid) from public,anon,authenticated;
grant execute on function public.help_queue_position(uuid) to authenticated;
alter publication supabase_realtime add table public.help_requests,public.help_queue_changes;
commit;
