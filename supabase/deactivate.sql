create or replace function public.deactivate_coupon_range(p_from integer, p_to integer, p_year integer default 2027)
returns integer language plpgsql security definer set search_path=public as $$
declare n integer;
begin
  if auth.uid() is null then raise exception 'Owner login required'; end if;
  if p_from < 1 or p_to > 2000 or p_from > p_to then raise exception 'Invalid serial range'; end if;
  update public.coupons
  set status='unissued', activated_on=null, expires_on=null
  where batch_year=p_year and serial_no between p_from and p_to and status='active';
  get diagnostics n = row_count;
  return n;
end $$;

revoke execute on function public.deactivate_coupon_range(integer,integer,integer) from public, anon;
grant execute on function public.deactivate_coupon_range(integer,integer,integer) to authenticated;
