begin;
create table public.products (
 id uuid primary key default gen_random_uuid(),
 series_id uuid references public.series(id),
 event_id uuid references public.events(id),
 name text not null,
 description text,
 price_usd numeric(8,2) not null check (price_usd >= 0),
 image_url text,
 stock int not null default 0 check (stock >= 0),
 created_at timestamptz not null default now(),
 check (num_nonnulls(series_id,event_id)=1)
);
create table public.orders (
 id uuid primary key default gen_random_uuid(),
 product_id uuid not null references public.products(id),
 event_id uuid not null references public.events(id),
 user_id uuid default auth.uid(),
 display_name text not null,
 pickup_code text not null unique default upper(substr(replace(gen_random_uuid()::text,'-',''),1,6)),
 picked_up_at timestamptz,
 created_at timestamptz not null default now()
);
create index products_series_idx on public.products(series_id);
create index products_event_idx on public.products(event_id);
create index orders_event_user_idx on public.orders(event_id,user_id);
alter table public.products enable row level security;
alter table public.orders enable row level security;
create policy products_read on public.products for select using (true);
create policy products_insert on public.products for insert to authenticated with check (is_organizer(event_id) or is_series_admin(series_id));
create policy products_update on public.products for update to authenticated using (is_organizer(event_id) or is_series_admin(series_id)) with check (is_organizer(event_id) or is_series_admin(series_id));
create policy orders_read on public.orders for select to authenticated using (user_id=auth.uid() or is_organizer(event_id));
revoke all on public.products,public.orders from public,anon,authenticated;
grant select on public.products to anon,authenticated;
grant insert,update on public.products to authenticated;
grant select on public.orders to authenticated;
create function public.reserve_product(p_product uuid,p_event uuid) returns text
language plpgsql security definer set search_path = public as $$
declare p products; n text; code text;
begin
 select display_name into n from members where event_id=p_event and user_id=auth.uid();
 if auth.uid() is null or n is null or not is_member(p_event) then raise exception 'Debes unirte al evento'; end if;
 select * into p from products where id=p_product for update;
 if p.id is null or not (coalesce(p.event_id=p_event,false) or
   (p.event_id is null and exists(select 1 from events where id=p_event and series_id=p.series_id))) then
   raise exception 'Producto no disponible en este evento';
 end if;
 if p.stock <= 0 then raise exception 'Agotado'; end if;
 update products set stock=stock-1 where id=p.id;
 -- A code collision retries only the insert, never the stock decrement.
 loop
  begin
   insert into orders(product_id,event_id,user_id,display_name) values(p.id,p_event,auth.uid(),n) returning pickup_code into code;
   exit;
  exception when unique_violation then null;
  end;
 end loop;
 return code;
end $$;
create function public.deliver_order(p_event uuid,p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o orders; label text;
begin
 if auth.uid() is null or not is_organizer(p_event) then raise exception 'Solo organizadores'; end if;
 select * into o from orders where event_id=p_event and pickup_code=upper(trim(p_code)) for update;
 if o.id is null then raise exception 'Código no válido'; end if;
 if o.user_id is null then raise exception 'No está reservado'; end if;
 if o.picked_up_at is not null then raise exception 'Ya fue entregado a las %',to_char(o.picked_up_at at time zone 'America/El_Salvador','HH24:MI'); end if;
 update orders set picked_up_at=now() where id=o.id;
 select name into label from products where id=o.product_id;
 return jsonb_build_object('label',label,'name',o.display_name);
end $$;
revoke all on function public.reserve_product(uuid,uuid),public.deliver_order(uuid,text) from public,anon;
grant execute on function public.reserve_product(uuid,uuid),public.deliver_order(uuid,text) to authenticated;
alter publication supabase_realtime add table public.products,public.orders;
insert into public.products(series_id,name,description,price_usd,image_url,stock) values
 ('00000000-0000-0000-0000-0000000b0d10','Camiseta Builder Day','Camiseta de algodón sin estampado.',15,'img/p-builderday-shirt.jpg',50),
 ('00000000-0000-0000-0000-0000000b0d10','Sticker pack','Pack de stickers geométricos.',3,'img/p-builderday-stickers.jpg',100),
 ('00000000-0000-0000-0000-0000000b0d10','Taza','Taza de cerámica.',8,'img/p-builderday-mug.jpg',50),
 ('00000000-0000-0000-0000-00000005e3a0','Gorra Las Vegas 2026','Gorra negra sin estampado.',25,'img/p-sema-cap.jpg',50),
 ('00000000-0000-0000-0000-00000005e3a0','Llavero de pistón','Pistón en miniatura de metal.',10,'img/p-sema-keychain.jpg',100),
 ('00000000-0000-0000-0000-00000005e3a0','Póster de exhibición','Arte automotriz sin marco.',12,'img/p-sema-poster.jpg',50);
commit;
