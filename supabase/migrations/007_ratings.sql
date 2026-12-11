begin;
create table public.ratings (
  item_id uuid references public.items(id) on delete cascade,
  user_id uuid default auth.uid(),
  stars int not null check (stars between 1 and 5),
  comment text check (length(comment) <= 280),
  created_at timestamptz not null default now(),
  primary key (item_id, user_id)
);
alter table public.ratings enable row level security;
create policy ratings_read on public.ratings for select using (user_id = auth.uid());
create policy ratings_insert on public.ratings for insert with check (
  user_id = auth.uid() and exists (
    select 1 from public.items i where i.id = item_id and i.type = 'talk'
      and (public.is_member(i.event_id) or (i.event_id is null and public.in_series(i.series_id)))
  )
);
create policy ratings_update on public.ratings for update using (
  user_id = auth.uid() and exists (
    select 1 from public.items i where i.id = item_id and i.type = 'talk'
      and (public.is_member(i.event_id) or (i.event_id is null and public.in_series(i.series_id)))
  )
) with check (
  user_id = auth.uid() and exists (
    select 1 from public.items i where i.id = item_id and i.type = 'talk'
      and (public.is_member(i.event_id) or (i.event_id is null and public.in_series(i.series_id)))
  )
);
revoke all on public.ratings from public, anon, authenticated;
grant select on public.ratings to authenticated;
grant insert (item_id, user_id, stars, comment) on public.ratings to authenticated;
grant update (stars, comment) on public.ratings to authenticated;
create function public.talk_scores(p_event uuid)
returns table (item_id uuid, avg numeric, n int)
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null or not public.is_member(p_event) then
    raise exception 'Debes unirte al evento';
  end if;
  return query
    select i.id, avg(r.stars), count(r.user_id)::int
    from public.items i
    left join public.ratings r on r.item_id = i.id
    where i.type = 'talk' and (i.event_id = p_event or
      (i.event_id is null and i.series_id = (select e.series_id from public.events e where e.id = p_event)))
    group by i.id;
end $$;
revoke all on function public.talk_scores(uuid) from public, anon;
grant execute on function public.talk_scores(uuid) to authenticated;
commit;
