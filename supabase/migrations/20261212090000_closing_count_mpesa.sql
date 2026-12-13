/*
  Chunk 38: M-Pesa received in the closing count (D102).
  Old counts keep all three M-Pesa columns empty and show as not counted.
  The old four argument submit_closing_count is dropped so nobody can skip the M-Pesa figure.
*/

alter table public.closing_counts
  add column counted_mpesa_minor bigint,
  add column expected_mpesa_minor bigint,
  add column mpesa_difference_minor bigint;

alter table public.closing_counts
  add constraint closing_counts_mpesa_all_or_none check (
    (counted_mpesa_minor is null and expected_mpesa_minor is null and mpesa_difference_minor is null)
    or (counted_mpesa_minor is not null and expected_mpesa_minor is not null and mpesa_difference_minor is not null)
  ),
  add constraint closing_counts_counted_mpesa_range check (
    counted_mpesa_minor is null
    or (counted_mpesa_minor >= 0 and counted_mpesa_minor <= 100000000000)
  ),
  add constraint closing_counts_mpesa_difference check (
    mpesa_difference_minor is null
    or mpesa_difference_minor = counted_mpesa_minor - expected_mpesa_minor
  );

drop function public.submit_closing_count(uuid, bigint, jsonb, text);

create function public.submit_closing_count(
  target_shop_id uuid,
  cash_counted_minor bigint,
  mpesa_counted_minor bigint,
  item_list jsonb,
  count_note text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  clean_note text := nullif(pg_catalog.btrim(coalesce(count_note, '')), '');
  line_count integer;
  known_count integer;
  todays integer;
  prev public.cash_ups%rowtype;
  have_float boolean;
  from_day date;
  opening bigint;
  figures jsonb;
  expected bigint;
  mpesa_orders bigint;
  mpesa_quick bigint;
  expected_mpesa bigint;
  new_id uuid;
begin
  if target_shop_id is null or not coalesce(public.is_shop_member(target_shop_id), false) then
    raise exception 'You are not on this shop team' using errcode = '42501';
  end if;

  if cash_counted_minor is null or cash_counted_minor < 0 or cash_counted_minor > 100000000000 then
    raise exception 'Please check the cash amount' using errcode = '22023';
  end if;

  if mpesa_counted_minor is null or mpesa_counted_minor < 0 or mpesa_counted_minor > 100000000000 then
    raise exception 'Please check the M-Pesa amount' using errcode = '22023';
  end if;

  if clean_note is not null and pg_catalog.char_length(clean_note) > 200 then
    raise exception 'That note is too long' using errcode = '22023';
  end if;

  if item_list is null or pg_catalog.jsonb_typeof(item_list) <> 'array' then
    raise exception 'The counts are not valid' using errcode = '22023';
  end if;
  line_count := pg_catalog.jsonb_array_length(item_list);
  if line_count > 300 then
    raise exception 'The counts are not valid' using errcode = '22023';
  end if;

  if exists (
    select 1
    from pg_catalog.jsonb_array_elements(item_list) as e(item)
    where pg_catalog.jsonb_typeof(e.item) <> 'object'
       or coalesce(e.item ->> 'product_id', '') !~ uuid_pattern
       or (
         case
           when coalesce(e.item ->> 'quantity', '') ~ '^[0-9]{1,6}$' then (e.item ->> 'quantity')::integer
           else -1
         end
       ) not between 0 and 100000
  ) then
    raise exception 'The counts are not valid' using errcode = '22023';
  end if;

  if (
    select pg_catalog.count(distinct e.item ->> 'product_id')
    from pg_catalog.jsonb_array_elements(item_list) as e(item)
  ) <> line_count then
    raise exception 'The counts are not valid' using errcode = '22023';
  end if;

  select pg_catalog.count(*) into known_count
  from public.products p
  where p.shop_id = target_shop_id
    and p.id in (
      select (e.item ->> 'product_id')::uuid
      from pg_catalog.jsonb_array_elements(item_list) as e(item)
    );
  if known_count <> line_count then
    raise exception 'One of the items is not available' using errcode = 'SF002';
  end if;

  /* Same lock order as every cash writer, so the figures cannot move while we read them */
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || target_shop_id::text));
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('orders:' || target_shop_id::text));

  select pg_catalog.count(*) into todays
  from public.closing_counts c
  where c.shop_id = target_shop_id and c.count_date = today_nairobi;
  if todays >= 3 then
    raise exception 'Too many counts were saved today' using errcode = 'SF021';
  end if;

  select * into prev
  from public.cash_ups c
  where c.shop_id = target_shop_id and c.voided_at is null
  order by c.up_to_date desc
  limit 1;
  have_float := found;

  if have_float then
    from_day := prev.up_to_date + 1;
    opening := prev.next_float_minor;
  else
    from_day := today_nairobi;
    opening := 0;
  end if;

  figures := public.cash_up_figures(target_shop_id, from_day, today_nairobi);
  expected := opening
    + (figures ->> 'cash_orders_minor')::bigint
    + (figures ->> 'cash_quick_minor')::bigint
    - (figures ->> 'cash_expenses_minor')::bigint;

  /* Expected M-Pesa: orders paid by M-Pesa today, by the day the payment was confirmed */
  select coalesce(pg_catalog.sum(o.total_minor), 0)::bigint into mpesa_orders
  from public.orders o
  where o.shop_id = target_shop_id
    and o.status in ('paid', 'completed')
    and o.paid_method = 'mpesa'
    and o.paid_at is not null
    and (o.paid_at at time zone 'Africa/Nairobi')::date = today_nairobi;

  /* Expected M-Pesa: live M-Pesa quick sales of today, the received amount, expenses not subtracted */
  select coalesce(pg_catalog.sum(q.received_minor), 0)::bigint into mpesa_quick
  from public.quick_sales q
  where q.shop_id = target_shop_id
    and q.method = 'mpesa'
    and q.voided_at is null
    and q.sale_date = today_nairobi;

  expected_mpesa := mpesa_orders + mpesa_quick;

  insert into public.closing_counts (
    shop_id, count_date, counted_cash_minor, expected_cash_minor, cash_difference_minor,
    float_known, note, created_by,
    counted_mpesa_minor, expected_mpesa_minor, mpesa_difference_minor
  )
  values (
    target_shop_id, today_nairobi, cash_counted_minor, expected,
    cash_counted_minor - expected, have_float, clean_note, (select auth.uid()),
    mpesa_counted_minor, expected_mpesa, mpesa_counted_minor - expected_mpesa
  )
  returning id into new_id;

  /* One row for every product that was typed, and for every product that has stock but was not typed */
  insert into public.closing_count_items (
    closing_count_id, shop_id, product_id, product_name, counted_qty, expected_qty, unit_price_minor
  )
  select
    new_id, target_shop_id, p.id, p.name, t.qty, coalesce(s.on_hand, 0)::integer, p.price_minor
  from public.products p
  left join (
    select (e.item ->> 'product_id')::uuid as pid, (e.item ->> 'quantity')::integer as qty
    from pg_catalog.jsonb_array_elements(item_list) as e(item)
  ) t on t.pid = p.id
  left join (
    select v.product_id, pg_catalog.sum(m.quantity_change)::bigint as on_hand
    from public.product_variants v
    join public.stock_movements m on m.variant_id = v.id
    where v.shop_id = target_shop_id
    group by v.product_id
  ) s on s.product_id = p.id
  where p.shop_id = target_shop_id
    and (t.pid is not null or coalesce(s.on_hand, 0) > 0);

  return new_id;
end;
$function$;

revoke all on function public.submit_closing_count(uuid, bigint, bigint, jsonb, text) from public, anon;
grant execute on function public.submit_closing_count(uuid, bigint, bigint, jsonb, text) to authenticated;

create or replace function public.get_closing_count_report(target_shop_id uuid, report_day date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
begin
  if target_shop_id is null
     or not coalesce(public.has_shop_role(target_shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can see the counts' using errcode = '42501';
  end if;

  if report_day is null or report_day > today_nairobi or report_day < today_nairobi - 400 then
    raise exception 'Please choose a valid day' using errcode = '22023';
  end if;

  return coalesce((
    select pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'id', c.id,
        'created_at', c.created_at,
        'counted_by_role', coalesce((
          select m.role::text
          from public.shop_members m
          where m.shop_id = c.shop_id and m.user_id = c.created_by
          order by m.is_active desc
          limit 1
        ), 'former'),
        'counted_cash_minor', c.counted_cash_minor,
        'expected_cash_minor', c.expected_cash_minor,
        'cash_difference_minor', c.cash_difference_minor,
        'float_known', c.float_known,
        'note', c.note,
        'cash_after_minor',
          coalesce((
            select pg_catalog.sum(o.total_minor)
            from public.orders o
            where o.shop_id = c.shop_id
              and o.status in ('paid', 'completed')
              and o.paid_method = 'cash'
              and o.paid_at > c.created_at
          ), 0)::bigint
          + coalesce((
            select pg_catalog.sum(q.received_minor)
            from public.quick_sales q
            where q.shop_id = c.shop_id
              and q.method = 'cash'
              and q.voided_at is null
              and q.created_at > c.created_at
          ), 0)::bigint
          - coalesce((
            select pg_catalog.sum(e.amount_minor)
            from public.expenses e
            where e.shop_id = c.shop_id
              and e.paid_from = 'cash'
              and e.voided_at is null
              and e.created_at > c.created_at
          ), 0)::bigint,
        'counted_mpesa_minor', c.counted_mpesa_minor,
        'expected_mpesa_minor', c.expected_mpesa_minor,
        'mpesa_difference_minor', c.mpesa_difference_minor,
        'mpesa_after_minor',
          case
            when c.counted_mpesa_minor is null then null
            else
              coalesce((
                select pg_catalog.sum(o.total_minor)
                from public.orders o
                where o.shop_id = c.shop_id
                  and o.status in ('paid', 'completed')
                  and o.paid_method = 'mpesa'
                  and o.paid_at > c.created_at
              ), 0)::bigint
              + coalesce((
                select pg_catalog.sum(q.received_minor)
                from public.quick_sales q
                where q.shop_id = c.shop_id
                  and q.method = 'mpesa'
                  and q.voided_at is null
                  and q.created_at > c.created_at
              ), 0)::bigint
          end,
        'items', coalesce((
          select pg_catalog.jsonb_agg(
            pg_catalog.jsonb_build_object(
              'product_name', i.product_name,
              'counted_qty', i.counted_qty,
              'expected_qty', i.expected_qty,
              'unit_price_minor', i.unit_price_minor
            )
            order by i.product_name
          )
          from public.closing_count_items i
          where i.closing_count_id = c.id
        ), '[]'::jsonb)
      )
      order by c.created_at desc
    )
    from public.closing_counts c
    where c.shop_id = target_shop_id and c.count_date = report_day
  ), '[]'::jsonb);
end;
$function$;
