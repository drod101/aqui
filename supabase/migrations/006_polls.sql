begin;
create table public.polls (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events(id) on delete cascade,
  question text not null check (length(btrim(question)) between 1 and 280),
  options text[] not null check (array_ndims(options) = 1 and array_lower(options, 1) = 1 and cardinality(options) between 2 and 5 and array_position(options, null) is null),
  status text not null default 'open' check (status in ('open', 'closed')),
  created_at timestamptz not null default now()
);
create index polls_event on public.polls(event_id);
create table public.poll_votes (
  poll_id uuid references public.polls(id) on delete cascade,
  user_id uuid default auth.uid(),
  option_index int not null check (option_index >= 0),
  primary key (poll_id, user_id)
);
alter table public.polls enable row level security;
alter table public.poll_votes enable row level security;
create policy polls_read on public.polls for select using (public.is_member(event_id));
create policy polls_insert on public.polls for insert with check (public.is_organizer(event_id));
create policy polls_update on public.polls for update using (public.is_organizer(event_id)) with check (public.is_organizer(event_id));
create policy poll_votes_read on public.poll_votes for select using (
  exists (select 1 from public.polls p where p.id = poll_id and public.is_member(p.event_id))
);
create policy poll_votes_insert on public.poll_votes for insert with check (
  user_id = auth.uid() and exists (select 1 from public.polls p where p.id = poll_id and p.status = 'open' and public.is_member(p.event_id) and option_index < cardinality(p.options))
);
-- Serialize votes with closing a poll, and validate the zero-based option index.
create function public.validate_poll_vote() returns trigger
language plpgsql security definer set search_path = public as $$
declare p public.polls;
begin
  select * into p from public.polls where id = new.poll_id for share;
  if p.id is null or p.status <> 'open' or new.option_index < 0 or new.option_index >= cardinality(p.options) then
    raise exception 'Encuesta cerrada u opción no válida';
  end if;
  return new;
end $$;
revoke all on function public.validate_poll_vote() from public, anon, authenticated;
create trigger poll_vote_valid before insert on public.poll_votes for each row execute function public.validate_poll_vote();
revoke all on public.polls, public.poll_votes from public, anon, authenticated;
grant select on public.polls, public.poll_votes to authenticated;
grant insert (event_id, question, options) on public.polls to authenticated;
grant update (status) on public.polls to authenticated;
grant insert (poll_id, user_id, option_index) on public.poll_votes to authenticated;
alter publication supabase_realtime add table public.polls, public.poll_votes;
commit;
