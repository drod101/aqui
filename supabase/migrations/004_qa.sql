begin;

create table public.questions (
  id uuid primary key default gen_random_uuid(),
  event_id uuid references public.events(id) on delete cascade,
  item_id uuid references public.items(id) on delete cascade,
  user_id uuid default auth.uid(),
  display_name text,
  body text not null check (length(body) between 3 and 280),
  votes int default 0,
  answered bool default false,
  created_at timestamptz default now()
);
create table public.question_votes (
  question_id uuid references public.questions(id) on delete cascade,
  user_id uuid default auth.uid(),
  primary key (question_id, user_id)
);
create index questions_event on public.questions(event_id);
alter table public.questions enable row level security;
alter table public.question_votes enable row level security;
create policy questions_read on public.questions for select using (public.is_member(event_id));
create policy questions_insert on public.questions for insert
  with check (user_id = auth.uid() and public.is_member(event_id));
create policy questions_answer on public.questions for update
  using (public.is_organizer(event_id)) with check (public.is_organizer(event_id));
create policy question_votes_read on public.question_votes for select using (
  exists (select 1 from public.questions q where q.id = question_id and public.is_member(q.event_id))
);
-- Column grants prevent forged vote counts and edits beyond answered.
revoke all on public.questions, public.question_votes from public, anon, authenticated;
grant select on public.questions, public.question_votes to authenticated;
grant insert (event_id, item_id, user_id, display_name, body) on public.questions to authenticated;
grant update (answered) on public.questions to authenticated;

create function public.vote_question(p_q uuid) returns boolean
language plpgsql security definer set search_path = public as $$
declare question_event uuid; inserted_count int;
begin
  select event_id into question_event from public.questions where id = p_q for update;
  if auth.uid() is null or question_event is null or not public.is_member(question_event) then
    raise exception 'Debes unirte al evento';
  end if;
  insert into public.question_votes(question_id, user_id) values (p_q, auth.uid())
    on conflict do nothing;
  get diagnostics inserted_count = row_count;
  if inserted_count = 0 then return false; end if;
  update public.questions set votes = votes + 1 where id = p_q;
  return true;
end $$;
revoke all on function public.vote_question(uuid) from public, anon;
grant execute on function public.vote_question(uuid) to authenticated;
alter publication supabase_realtime add table public.questions, public.question_votes;
commit;
