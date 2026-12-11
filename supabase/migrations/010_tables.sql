begin;

create table public.venue_spots (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events(id) on delete cascade,
  code text not null,
  label text,
  person text,
  note text,
  x int not null,
  y int not null,
  unique (event_id, code)
);
alter table public.venue_spots enable row level security;
create policy venue_spots_read on public.venue_spots for select using (true);
create policy venue_spots_insert on public.venue_spots for insert to authenticated with check (public.is_organizer(event_id));
create policy venue_spots_update on public.venue_spots for update to authenticated using (public.is_organizer(event_id)) with check (public.is_organizer(event_id));
create policy venue_spots_delete on public.venue_spots for delete to authenticated using (public.is_organizer(event_id));
revoke all on public.venue_spots from anon, authenticated;
grant select on public.venue_spots to anon, authenticated;
grant insert, update, delete on public.venue_spots to authenticated;

-- Coordinates are zero-based grid columns and rows; the entrance is below row E.
insert into public.venue_spots (event_id,code,label,person,note,x,y)
select e.id,s.code,s.label,s.person,s.note,s.x,s.y
from public.events e cross join (values
 ('A1','Mesa','Walter Morales',null,0,0),
 ('A3','Mesa','Bryan Escobar',null,2,0),
 ('C1','Mesa','Saul Calderon','Primera vez construyendo',0,2),
 ('D2','Mesa','Carol Monroe',null,1,3),
 ('E1','Mesa','Daniela Huezo',null,0,4),
 ('E3','Mesa','Nelson Zepeda',null,2,4),
 ('Puerta','Entrada','Josué López',null,1,5)
) as s(code,label,person,note,x,y)
where e.join_code='SAL';

-- Copy booth details from the existing hall items, preferring the exhibitor listing.
insert into public.venue_spots (event_id,code,label,person,note,x,y)
select e.id,s.code,i.title,i.speaker,i.body,s.x,0
from (values
 ('SEMAW','55033',0), ('SEMAC','22200',0),
 ('SEMAC','22357',1), ('SEMAC','22463',2), ('SEMASL','43253',0)
) as s(join_code,code,x)
join public.events e on e.join_code=s.join_code
cross join lateral (
 select title,speaker,body from public.items
 where event_id=e.id and body like '%Booth '||s.code||'%'
 order by (type='sponsor') desc,created_at,id limit 1
) i;

alter publication supabase_realtime add table public.venue_spots;
commit;
