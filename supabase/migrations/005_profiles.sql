begin;
alter table public.members
  add column company text,
  add column job_title text,
  add column linkedin_url text,
  add column looking_for text,
  add column visible bool default true;

create function public.update_profile(p_event uuid, p_company text, p_title text, p_linkedin text, p_looking text, p_visible bool)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Inicia sesión'; end if;
  update public.members set company = nullif(trim(p_company), ''),
    job_title = nullif(trim(p_title), ''), linkedin_url = nullif(trim(p_linkedin), ''),
    looking_for = nullif(trim(p_looking), ''), visible = coalesce(p_visible, false)
    where event_id = p_event and user_id = auth.uid();
  if not found then raise exception 'Debes unirte al evento'; end if;
  return true;
end $$;
revoke all on function public.update_profile(uuid,text,text,text,text,bool) from public, anon;
grant execute on function public.update_profile(uuid,text,text,text,text,bool) to authenticated;

create table public.contacts (
  event_id uuid not null references public.events(id) on delete cascade,
  from_user uuid not null default auth.uid(),
  to_user uuid not null,
  created_at timestamptz not null default now(),
  primary key (event_id, from_user, to_user),
  foreign key (event_id, from_user) references public.members(event_id, user_id) on delete cascade,
  foreign key (event_id, to_user) references public.members(event_id, user_id) on delete cascade
);
alter table public.contacts enable row level security;
create policy contacts_insert on public.contacts for insert to authenticated with check (
  from_user = auth.uid()
  and exists (select 1 from public.members m where m.event_id = contacts.event_id and m.user_id = auth.uid())
  and exists (select 1 from public.members m where m.event_id = contacts.event_id and m.user_id = contacts.to_user)
);
create policy contacts_read on public.contacts for select to authenticated
  using (from_user = auth.uid() or to_user = auth.uid());
revoke all on public.contacts from public, anon, authenticated;
grant select on public.contacts to authenticated;
grant insert (event_id, from_user, to_user) on public.contacts to authenticated;
alter publication supabase_realtime add table public.contacts;
commit;
