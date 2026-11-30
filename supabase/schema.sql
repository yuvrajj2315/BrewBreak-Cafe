-- Run in Supabase SQL Editor, then run seed.sql.
create extension if not exists pgcrypto;
create table if not exists public.products (
 id uuid primary key default gen_random_uuid(), name text not null, category text not null,
 description text not null default '', diet text not null check(diet in ('veg','egg','nonveg')),
 type text not null check(type in ('menu','combo')), price integer not null check(price between 1 and 10000),
 available boolean not null default true, image_url text, sort_order integer not null default 0,
 updated_at timestamptz not null default now()
);
create table if not exists public.admin_users (
 user_id uuid primary key references auth.users(id) on delete cascade
);
create table if not exists public.orders (
 id uuid primary key default gen_random_uuid(), order_number text unique not null,
 tracking_hash text unique not null, idempotency_key uuid unique not null, customer_name text not null, phone text not null,
 instructions text not null default '', fulfilment text not null check(fulfilment in ('campus_pickup','takeaway')),
 payment_method text not null check(payment_method='pay_at_counter'),
 status text not null default 'pending' check(status in ('pending','accepted','rejected','preparing','ready_for_pickup','completed','cancelled')),
 total integer not null check(total>0), created_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
create table if not exists public.order_status_history (id bigint generated always as identity primary key, order_id uuid not null references public.orders(id) on delete cascade, previous_status text, new_status text not null, changed_at timestamptz not null default now());
create table if not exists public.order_items (
 id bigint generated always as identity primary key, order_id uuid not null references public.orders(id) on delete cascade,
 product_id uuid not null references public.products(id), product_name text not null,
 unit_price integer not null check(unit_price>0),quantity integer not null check(quantity between 1 and 30),
 unique(order_id,product_id)
);
create or replace function public.set_updated_at() returns trigger language plpgsql as $$ begin new.updated_at=now();return new;end $$;
drop trigger if exists orders_updated on public.orders;
create trigger orders_updated before update on public.orders for each row execute function public.set_updated_at();
drop trigger if exists products_updated on public.products;
create trigger products_updated before update on public.products for each row execute function public.set_updated_at();
alter table public.products enable row level security;
alter table public.admin_users enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.order_status_history enable row level security;
-- No policies: anonymous and ordinary authenticated clients have zero direct table access.
revoke all on public.products,public.admin_users,public.orders,public.order_items,public.order_status_history from anon,authenticated;
revoke all on all sequences in schema public from anon,authenticated;
-- Transactional, server-calculated order creation; callable ONLY by service_role.
create or replace function public.create_order(
 p_customer_name text,p_phone text,p_instructions text,p_fulfilment text,p_payment_method text,
 p_items jsonb,p_tracking_hash text,p_idempotency_key uuid)
returns jsonb language plpgsql security invoker set search_path=public as $$
declare v_existing record;v_order_id uuid;v_number text;v_total integer:=0;v_entry jsonb;v_p record;v_qty integer;v_count integer:=0;v_id uuid;v_seen uuid[]:=array[]::uuid[];
begin
 select order_number,total into v_existing from public.orders where idempotency_key=p_idempotency_key;
 if found then return jsonb_build_object('order_number',v_existing.order_number,'total',v_existing.total);end if;
 if length(trim(p_customer_name)) not between 2 and 80 or p_phone !~ '^\+?[0-9 ()-]{10,20}$' or length(p_instructions)>500 or p_fulfilment not in ('campus_pickup','takeaway') or p_payment_method<>'pay_at_counter' or p_tracking_hash !~ '^[a-f0-9]{64}$' then raise exception 'Invalid order data';end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items) not between 1 and 40 then raise exception 'Invalid cart';end if;
 for v_entry in select value from jsonb_array_elements(p_items) loop
  v_count:=v_count+1;
  if (v_entry->>'quantity') !~ '^[0-9]+$' then raise exception 'Invalid quantity';end if;
  v_qty:=(v_entry->>'quantity')::integer;
  if v_qty not between 1 and 30 then raise exception 'Invalid quantity';end if;
  v_id:=(v_entry->>'product_id')::uuid;
  select id,name,price,available into v_p from public.products where id=v_id for share;
  if not found or not v_p.available then raise exception 'Product unavailable';end if;
  if v_id=any(v_seen) then raise exception 'Duplicate product';end if;
  v_seen:=array_append(v_seen,v_id);
  v_total:=v_total+v_p.price*v_qty;
 end loop;
 if v_total<1 or v_total>300000 then raise exception 'Invalid total';end if;
 v_order_id:=gen_random_uuid();v_number:='BB-'||upper(substr(replace(v_order_id::text,'-',''),1,12));
 insert into public.orders(id,order_number,tracking_hash,idempotency_key,customer_name,phone,instructions,fulfilment,payment_method,total)
 values(v_order_id,v_number,p_tracking_hash,p_idempotency_key,trim(p_customer_name),trim(p_phone),coalesce(p_instructions,''),p_fulfilment,p_payment_method,v_total);
 for v_entry in select value from jsonb_array_elements(p_items) loop
  v_id:=(v_entry->>'product_id')::uuid;v_qty:=(v_entry->>'quantity')::integer;
  select id,name,price into v_p from public.products where id=v_id;
  insert into public.order_items(order_id,product_id,product_name,unit_price,quantity) values(v_order_id,v_id,v_p.name,v_p.price,v_qty);
 end loop;
 insert into public.order_status_history(order_id,previous_status,new_status) values(v_order_id,null,'pending');
 return jsonb_build_object('order_number',v_number,'total',v_total);
end $$;
revoke all on function public.create_order(text,text,text,text,text,jsonb,text,uuid) from public,anon,authenticated;
grant execute on function public.create_order(text,text,text,text,text,jsonb,text,uuid) to service_role;
create index if not exists orders_created_idx on public.orders(created_at desc);
create index if not exists orders_status_idx on public.orders(status);

create index if not exists history_order_idx on public.order_status_history(order_id,changed_at);

-- Atomic transition prevents two administrators from overwriting each other.
create or replace function public.admin_change_status(p_order_id uuid,p_new_status text)
returns boolean language plpgsql security invoker set search_path=public as $$
declare old_status text;
begin
 select status into old_status from public.orders where id=p_order_id for update;
 if not found then return false;end if;
 if not ((old_status='pending' and p_new_status in ('accepted','rejected','cancelled'))
 or (old_status='accepted' and p_new_status in ('preparing','rejected','cancelled'))
 or (old_status='preparing' and p_new_status in ('ready_for_pickup','cancelled'))
 or (old_status='ready_for_pickup' and p_new_status='completed')) then return false;end if;
 update public.orders set status=p_new_status where id=p_order_id;
 insert into public.order_status_history(order_id,previous_status,new_status) values(p_order_id,old_status,p_new_status);
 return true;
end $$;
revoke all on function public.admin_change_status(uuid,text) from public,anon,authenticated;
grant execute on function public.admin_change_status(uuid,text) to service_role;
