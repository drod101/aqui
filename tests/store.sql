-- Run against Supabase with the management query API. All fixtures roll back.
begin;
do $$
declare
 owner_id uuid:=gen_random_uuid(); attendee uuid:=gen_random_uuid(); outsider uuid:=gen_random_uuid();
 s uuid:=gen_random_uuid(); e uuid:=gen_random_uuid(); other_event uuid:=gen_random_uuid();
 p uuid:=gen_random_uuid(); other_product uuid:=gen_random_uuid(); code text; delivered jsonb;
begin
 insert into auth.users(id) values(owner_id),(attendee),(outsider);
 insert into public.series(id,name,created_by) values(s,'Store test series',owner_id);
 insert into public.events(id,series_id,city,name,created_by) values(e,s,'Test','Store test',owner_id);
 insert into public.events(id,city,name,created_by) values(other_event,'Test','Other store test',owner_id);
 insert into public.members(event_id,user_id,display_name) values(e,attendee,'Store test attendee'),(other_event,attendee,'Store test attendee');
 insert into public.products(id,series_id,name,price_usd,stock) values(p,s,'Test product',1,1);
 insert into public.products(id,event_id,name,price_usd,stock) values(other_product,other_event,'Other product',1,1);
 execute 'set local role authenticated';
 perform set_config('request.jwt.claim.sub',outsider::text,true);
 begin
  perform public.reserve_product(p,e); raise exception 'TEST: nonmember reserved';
 exception when raise_exception then if sqlerrm<>'Debes unirte al evento' then raise; end if; end;
 perform set_config('request.jwt.claim.sub',attendee::text,true);
 begin
  perform public.reserve_product(other_product,e); raise exception 'TEST: cross-event reservation';
 exception when raise_exception then if sqlerrm<>'Producto no disponible en este evento' then raise; end if; end;
 code:=public.reserve_product(p,e);
 if code !~ '^[A-Z0-9]{6}$' then raise exception 'TEST: bad pickup code'; end if;
 if (select stock from public.products where id=p)<>0 then raise exception 'TEST: stock not decremented'; end if;
 if (select count(*) from public.orders where event_id=e)<>1 then raise exception 'TEST: own order missing'; end if;
 begin
  perform public.reserve_product(p,e); raise exception 'TEST: oversold';
 exception when raise_exception then if sqlerrm<>'Agotado' then raise; end if; end;
 begin
  insert into public.orders(product_id,event_id,display_name) values(p,e,'Forged');
  raise exception 'TEST: direct order insert allowed';
 exception when insufficient_privilege then null; end;
 begin
  update public.products set stock=100 where id=p;
  if found then raise exception 'TEST: participant changed stock'; end if;
 exception when insufficient_privilege then null; end;
 begin
  perform public.deliver_order(e,code); raise exception 'TEST: participant delivered';
 exception when raise_exception then if sqlerrm<>'Solo organizadores' then raise; end if; end;
 perform set_config('request.jwt.claim.sub',outsider::text,true);
 if exists(select 1 from public.orders where event_id=e) then raise exception 'TEST: order privacy'; end if;
 perform set_config('request.jwt.claim.sub',owner_id::text,true);
 if (select count(*) from public.orders where event_id=e)<>1 then raise exception 'TEST: organizer cannot read'; end if;
 update public.products set description='Updated by series admin' where id=p;
 if not found then raise exception 'TEST: series admin cannot update'; end if;
 insert into public.products(event_id,name,price_usd,stock) values(e,'Organizer product',2,1);
 begin
  perform public.deliver_order(other_event,code); raise exception 'TEST: wrong event delivered';
 exception when raise_exception then if sqlerrm<>'Código no válido' then raise; end if; end;
 delivered:=public.deliver_order(e,lower(code));
 if delivered->>'name'<>'Store test attendee' or delivered->>'label'<>'Test product' then raise exception 'TEST: bad delivery result'; end if;
 begin
  perform public.deliver_order(e,code); raise exception 'TEST: duplicate delivery';
 exception when raise_exception then if sqlerrm not like 'Ya fue entregado a las __:__' then raise; end if; end;
 execute 'reset role';
end $$;
set local role anon;
select id,accent,ink,paper,hero_url,tagline,disclaimer from public.series where id in ('00000000-0000-0000-0000-0000000b0d10','00000000-0000-0000-0000-00000005e3a0');
select name,price_usd,stock from public.products order by name;
do $$ begin
 if has_column_privilege('anon','public.series','organizer_code','SELECT') then raise exception 'TEST: organizer secret exposed'; end if;
end $$;
reset role;
rollback;
select 'Store permission, stock, scope and delivery tests passed; fixtures rolled back' as result;
