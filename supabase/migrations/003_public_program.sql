-- Public program: talks and sponsors are readable by anyone (event agendas are public)
drop policy if exists items_public_program on public.items;
create policy items_public_program on public.items for select using (type in ('talk','sponsor'));
