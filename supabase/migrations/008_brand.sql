begin;
alter table public.series
  add column if not exists accent text,
  add column if not exists ink text,
  add column if not exists paper text,
  add column if not exists hero_url text,
  add column if not exists tagline text,
  add column if not exists disclaimer text;
grant select (accent,ink,paper,hero_url,tagline,disclaimer) on public.series to anon, authenticated;
update public.series set accent='#3ECF8E',paper='#121212',ink='#EDEDED',
 tagline='Catorce ciudades, un día, noventa minutos.',hero_url='img/builderday-hero.jpg',
 disclaimer='Demo independiente de Aquí con información pública. No afiliado ni respaldado por el organizador.'
 where id='00000000-0000-0000-0000-0000000b0d10';
update public.series set accent='#D71920',paper='#0E0E0E',ink='#F2F2F2',
 tagline='The premier automotive specialty products trade event.',hero_url='img/sema-hero.jpg',
 disclaimer='Demo independiente de Aquí con información pública. No afiliado ni respaldado por el organizador.'
 where id='00000000-0000-0000-0000-00000005e3a0';
commit;
