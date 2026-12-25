-- Pastryex × Sweetex Coupon System
-- Run in Supabase SQL Editor using the project owner account.
create extension if not exists pgcrypto;

create table if not exists public.coupons (
  id uuid primary key default gen_random_uuid(),
  serial_no integer not null check (serial_no between 1 and 2000),
  coupon_id text not null unique,
  batch_year integer not null,
  status text not null default 'unissued' check (status in ('unissued','active','redeemed','expired')),
  activated_on date,
  expires_on date,
  redeemed_at timestamptz,
  redeemed_category text check (redeemed_category in ('food','cake')),
  food_subtotal numeric(12,2),
  cake_subtotal numeric(12,2),
  discount_amount numeric(12,2),
  created_at timestamptz not null default now(),
  unique(batch_year, serial_no),
  constraint activation_dates_check check (
    (status = 'unissued' and activated_on is null and expires_on is null)
    or (status <> 'unissued' and activated_on is not null and expires_on is not null)
  )
);

create index if not exists coupons_status_idx on public.coupons(status);
create index if not exists coupons_coupon_id_idx on public.coupons(coupon_id);

alter table public.coupons enable row level security;

-- Authenticated owners only. Do not create staff accounts.
drop policy if exists "Authenticated owners can read coupons" on public.coupons;
create policy "Authenticated owners can read coupons"
on public.coupons for select to authenticated using (true);

-- Writes are intentionally performed through SECURITY DEFINER RPCs only.
revoke insert, update, delete on public.coupons from anon, authenticated;

create or replace function public.generate_annual_coupons(p_year integer default 2027)
returns integer language plpgsql security definer set search_path=public as $$
declare n integer;
begin
  if auth.uid() is null then raise exception 'Owner login required'; end if;
  if p_year < 2026 or p_year > 2100 then raise exception 'Invalid batch year'; end if;
  insert into public.coupons(serial_no,coupon_id,batch_year)
  select s, 'PX-'||p_year::text||'-'||lpad(s::text,4,'0'), p_year
  from generate_series(1,2000) s
  on conflict (batch_year, serial_no) do nothing;
  get diagnostics n = row_count;
  return n;
end $$;

create or replace function public.activate_coupon_range(p_from integer,p_to integer,p_year integer default 2027)
returns table(activated_count integer) language plpgsql security definer set search_path=public as $$
declare n integer;
begin
  if auth.uid() is null then raise exception 'Owner login required'; end if;
  if p_from < 1 or p_to > 2000 or p_from > p_to then raise exception 'Invalid serial range'; end if;
  update public.coupons c
  set status='active', activated_on=current_date,
      expires_on=(current_date + interval '3 months')::date
  where c.batch_year=p_year and c.serial_no between p_from and p_to and c.status='unissued';
  get diagnostics n = row_count;
  return query select n;
end $$;

create or replace function public.expire_due_coupons()
returns integer language plpgsql security definer set search_path=public as $$
declare n integer;
begin
  if auth.uid() is null then raise exception 'Owner login required'; end if;
  update public.coupons set status='expired'
  where status='active' and expires_on < current_date;
  get diagnostics n = row_count;
  return n;
end $$;

create or replace function public.activate_coupon_ids(p_coupon_ids text[])
returns table(activated_count integer) language plpgsql security definer set search_path=public as $$
declare n integer;
begin
  if auth.uid() is null then raise exception 'Owner login required'; end if;
  update public.coupons c
  set status='active', activated_on=current_date,
      expires_on=(current_date + interval '3 months')::date
  where c.coupon_id = any(p_coupon_ids) and c.status='unissued';
  get diagnostics n = row_count;
  return query select n;
end $$;

create or replace function public.redeem_coupon(
  p_coupon_id text,
  p_category text,
  p_food_subtotal numeric,
  p_cake_subtotal numeric
)
returns table(discount_amount numeric,coupon jsonb)
language plpgsql security definer set search_path=public as $$
declare c public.coupons%rowtype; d numeric;
begin
  if auth.uid() is null then raise exception 'Owner login required'; end if;
  if p_category not in ('food','cake') then raise exception 'Choose food or cake'; end if;
  if coalesce(p_food_subtotal,0)<0 or coalesce(p_cake_subtotal,0)<0 then raise exception 'Invalid subtotal'; end if;
  select * into c from public.coupons where coupon_id=p_coupon_id for update;
  if not found then raise exception 'Coupon not found'; end if;
  if c.status <> 'active' then raise exception 'Coupon is not active or has already been redeemed'; end if;
  if c.expires_on < current_date then
    update public.coupons set status='expired' where id=c.id;
    raise exception 'Coupon expired';
  end if;
  if p_category='food' then
    if coalesce(p_food_subtotal,0) <= 699 then raise exception 'Food subtotal must be above ₹699'; end if;
    d := round(p_food_subtotal*0.05,2);
  else
    if coalesce(p_cake_subtotal,0) <= 0 then raise exception 'Cake subtotal must be greater than zero'; end if;
    d := round(p_cake_subtotal*0.10,2);
  end if;
  update public.coupons set status='redeemed',redeemed_at=now(),redeemed_category=p_category,
    food_subtotal=coalesce(p_food_subtotal,0),cake_subtotal=coalesce(p_cake_subtotal,0),
    discount_amount=d where id=c.id returning * into c;
  return query select d,to_jsonb(c);
end $$;

create or replace function public.deactivate_coupon_range(p_from integer,p_to integer,p_year integer default 2027)
returns integer language plpgsql security definer set search_path=public as $$
declare n integer;
begin
  if auth.uid() is null then raise exception 'Owner login required'; end if;
  if p_from < 1 or p_to > 2000 or p_from > p_to then raise exception 'Invalid serial range'; end if;
  update public.coupons
  set status='unissued',activated_on=null,expires_on=null,
      redeemed_at=null,redeemed_category=null,food_subtotal=null,cake_subtotal=null,discount_amount=null
  where batch_year=p_year and serial_no between p_from and p_to and status='active';
  get diagnostics n=row_count;
  return n;
end $$;

revoke execute on function public.deactivate_coupon_range(integer,integer,integer) from public, anon;
grant execute on function public.deactivate_coupon_range(integer,integer,integer) to authenticated;

grant execute on function public.generate_annual_coupons(integer) to authenticated;
grant execute on function public.activate_coupon_range(integer,integer,integer) to authenticated;
grant execute on function public.expire_due_coupons() to authenticated;
grant execute on function public.activate_coupon_ids(text[]) to authenticated;
grant execute on function public.redeem_coupon(text,text,numeric,numeric) to authenticated;

-- IMPORTANT: Create owner login manually in Supabase Dashboard > Authentication > Users.
-- Disable public sign-ups in Authentication settings. Only owners you create can sign in.
