/* Chunk 36: quick sales with stock, cash up and the day lock on cash writes */

/* ---------- Tables ---------- */

create table public.quick_sales (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops (id),
  sale_date date not null,
  method public.payment_method not null,
  list_total_minor bigint not null check (list_total_minor >= 1 and list_total_minor <= 100000000000),
  received_minor bigint not null check (received_minor >= 1 and received_minor <= list_total_minor),
  note text check (note is null or char_length(note) between 1 and 200),
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  voided_at timestamptz,
  voided_by uuid references auth.users (id) on delete set null,
  void_reason text check (void_reason is null or char_length(void_reason) between 3 and 200),
  constraint quick_sales_void_pair check ((voided_at is null) = (void_reason is null)),
  constraint quick_sales_discount_note check (
    received_minor = list_total_minor or (note is not null and char_length(note) >= 3)
  ),
  constraint quick_sales_id_shop_key unique (id, shop_id)
);

create index quick_sales_shop_day_idx on public.quick_sales (shop_id, sale_date);
create index quick_sales_shop_created_idx on public.quick_sales (shop_id, created_at);

create table public.quick_sale_items (
  id uuid primary key default gen_random_uuid(),
  quick_sale_id uuid not null,
  shop_id uuid not null references public.shops (id),
  product_id uuid not null references public.products (id),
  variant_id uuid not null references public.product_variants (id),
  product_name text not null,
  variant_label text not null,
  quantity smallint not null check (quantity between 1 and 50),
  unit_price_minor integer not null check (unit_price_minor between 0 and 100000000),
  stock_movement_id uuid not null references public.stock_movements (id),
  constraint quick_sale_items_sale_fk foreign key (quick_sale_id, shop_id)
    references public.quick_sales (id, shop_id),
  constraint quick_sale_items_unique unique (quick_sale_id, variant_id)
);

create index quick_sale_items_sale_idx on public.quick_sale_items (quick_sale_id);

create table public.cash_ups (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops (id),
  up_to_date date not null,
  from_date date not null,
  opening_float_minor bigint not null check (opening_float_minor between 0 and 100000000000),
  cash_orders_minor bigint not null check (cash_orders_minor >= 0),
  cash_quick_minor bigint not null check (cash_quick_minor >= 0),
  cash_expenses_minor bigint not null check (cash_expenses_minor >= 0),
  expected_minor bigint not null,
  counted_minor bigint not null check (counted_minor between 0 and 100000000000),
  difference_minor bigint not null,
  taken_out_minor bigint not null check (taken_out_minor >= 0),
  next_float_minor bigint not null check (next_float_minor >= 0),
  note text check (note is null or char_length(note) between 3 and 200),
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  voided_at timestamptz,
  voided_by uuid references auth.users (id) on delete set null,
  void_reason text check (void_reason is null or char_length(void_reason) between 3 and 200),
  constraint cash_ups_dates check (from_date <= up_to_date),
  constraint cash_ups_expected check (
    expected_minor = opening_float_minor + cash_orders_minor + cash_quick_minor - cash_expenses_minor
  ),
  constraint cash_ups_difference check (difference_minor = counted_minor - expected_minor),
  constraint cash_ups_next_float check (
    taken_out_minor <= counted_minor and next_float_minor = counted_minor - taken_out_minor
  ),
  constraint cash_ups_difference_note check (difference_minor = 0 or note is not null),
  constraint cash_ups_void_pair check ((voided_at is null) = (void_reason is null))
);

create unique index cash_ups_one_per_day on public.cash_ups (shop_id, up_to_date)
  where voided_at is null;

/* ---------- Row security and minimum permissions ---------- */

alter table public.quick_sales enable row level security;
alter table public.quick_sale_items enable row level security;
alter table public.cash_ups enable row level security;

revoke all on table public.quick_sales, public.quick_sale_items, public.cash_ups
  from public, anon, authenticated;
grant select on table public.quick_sales, public.quick_sale_items, public.cash_ups to authenticated;

create policy "owners and managers read quick sales, staff read their own"
  on public.quick_sales for select to authenticated
  using (
    public.has_shop_role(shop_id, array['owner', 'manager']::public.shop_role[])
    or (public.is_shop_member(shop_id) and created_by = (select auth.uid()))
  );

create policy "quick sale items follow their quick sale"
  on public.quick_sale_items for select to authenticated
  using (exists (select 1 from public.quick_sales q where q.id = quick_sale_id));

create policy "only owners read cash ups"
  on public.cash_ups for select to authenticated
  using (public.has_shop_role(shop_id, array['owner']::public.shop_role[]));

/* ---------- Internal helpers, callable by nobody from outside ---------- */

create function public.cash_locked_through(target_shop_id uuid)
returns date
language sql
stable
security definer
set search_path = ''
as $$
  select pg_catalog.max(c.up_to_date)
  from public.cash_ups c
  where c.shop_id = target_shop_id and c.voided_at is null;
$$;

create function public.cash_up_figures(target_shop_id uuid, from_day date, to_day date)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select pg_catalog.jsonb_build_object(
    'cash_orders_minor', coalesce((
      select pg_catalog.sum(o.total_minor)
      from public.orders o
      where o.shop_id = target_shop_id
        and o.status in ('paid', 'completed')
        and o.paid_method = 'cash'
        and o.paid_at is not null
        and (o.paid_at at time zone 'Africa/Nairobi')::date between from_day and to_day
    ), 0)::bigint,
    'cash_quick_minor', coalesce((
      select pg_catalog.sum(q.received_minor)
      from public.quick_sales q
      where q.shop_id = target_shop_id
        and q.method = 'cash'
        and q.voided_at is null
        and q.sale_date between from_day and to_day
    ), 0)::bigint,
    'cash_expenses_minor', coalesce((
      select pg_catalog.sum(e.amount_minor)
      from public.expenses e
      where e.shop_id = target_shop_id
        and e.paid_from = 'cash'
        and e.voided_at is null
        and e.spent_on between from_day and to_day
    ), 0)::bigint,
    'discounts_minor', coalesce((
      select pg_catalog.sum(q.list_total_minor - q.received_minor)
      from public.quick_sales q
      where q.shop_id = target_shop_id
        and q.voided_at is null
        and q.sale_date between from_day and to_day
    ), 0)::bigint,
    'quick_count', (
      select pg_catalog.count(*)
      from public.quick_sales q
      where q.shop_id = target_shop_id
        and q.voided_at is null
        and q.sale_date between from_day and to_day
    )
  );
$$;

revoke all on function public.cash_locked_through(uuid) from public, anon, authenticated;
revoke all on function public.cash_up_figures(uuid, date, date) from public, anon, authenticated;

/* ---------- What a team member may sell ---------- */

create function public.list_sellable_variants(target_shop_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if target_shop_id is null or not coalesce(public.is_shop_member(target_shop_id), false) then
    raise exception 'You are not on this shop team' using errcode = '42501';
  end if;

  return coalesce((
    select pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object(
        'variant_id', x.variant_id,
        'product_name', x.product_name,
        'label', x.label,
        'unit_price_minor', x.unit_price,
        'on_hand', x.on_hand
      )
      order by x.product_name, x.label
    )
    from (
      select
        v.id as variant_id,
        p.name as product_name,
        coalesce(
          nullif(
            pg_catalog.concat_ws(
              ' / ', v.size, v.colour, v.shade,
              case when v.volume_ml is not null then v.volume_ml::text || ' ml' end
            ),
            ''
          ),
          'Standard'
        ) as label,
        coalesce(v.price_minor, p.price_minor)::bigint as unit_price,
        (
          select coalesce(pg_catalog.sum(m.quantity_change), 0)::bigint
          from public.stock_movements m
          where m.variant_id = v.id
        ) as on_hand
      from public.product_variants v
      join public.products p on p.id = v.product_id
      where v.shop_id = target_shop_id
        and v.is_active
        and p.status in ('active', 'draft')
      order by p.name, v.id
      limit 300
    ) x
  ), '[]'::jsonb);
end;
$$;

/* ---------- Quick sale ---------- */

create function public.add_quick_sale(
  target_shop_id uuid,
  item_list jsonb,
  sale_method public.payment_method,
  received_amount_minor bigint,
  sale_note text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  clean_note text := nullif(pg_catalog.btrim(coalesce(sale_note, '')), '');
  line_count integer;
  line record;
  valid_count integer := 0;
  on_hand bigint;
  list_total bigint := 0;
  recent integer;
  locked date;
  new_sale uuid;
  new_movement uuid;
  label text;
begin
  if target_shop_id is null or not coalesce(public.is_shop_member(target_shop_id), false) then
    raise exception 'You are not on this shop team' using errcode = '42501';
  end if;

  if sale_method is null
     or received_amount_minor is null
     or received_amount_minor < 1
     or received_amount_minor > 100000000000 then
    raise exception 'Please check the method and the amount' using errcode = '22023';
  end if;

  if clean_note is not null and pg_catalog.char_length(clean_note) > 200 then
    raise exception 'That note is too long' using errcode = '22023';
  end if;

  if item_list is null or pg_catalog.jsonb_typeof(item_list) <> 'array' then
    raise exception 'The items are not valid' using errcode = '22023';
  end if;
  line_count := pg_catalog.jsonb_array_length(item_list);
  if line_count < 1 or line_count > 20 then
    raise exception 'The items are not valid' using errcode = '22023';
  end if;

  if exists (
    select 1
    from pg_catalog.jsonb_array_elements(item_list) as e(item)
    where pg_catalog.jsonb_typeof(e.item) <> 'object'
       or coalesce(e.item ->> 'variant_id', '') !~ uuid_pattern
       or (
         case
           when coalesce(e.item ->> 'quantity', '') ~ '^[0-9]{1,2}$' then (e.item ->> 'quantity')::integer
           else 0
         end
       ) not between 1 and 50
  ) then
    raise exception 'The items are not valid' using errcode = '22023';
  end if;

  if (
    select pg_catalog.count(distinct e.item ->> 'variant_id')
    from pg_catalog.jsonb_array_elements(item_list) as e(item)
  ) <> line_count then
    raise exception 'The items are not valid' using errcode = '22023';
  end if;

  /* Lock order for every cash writer: cashbook first, then the function's own locks */
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || target_shop_id::text));

  if sale_method = 'cash' then
    locked := public.cash_locked_through(target_shop_id);
    if locked is not null and today_nairobi <= locked then
      raise exception 'Cash for this day is already counted' using errcode = 'SF019';
    end if;
  end if;

  select pg_catalog.count(*) into recent
  from public.quick_sales q
  where q.shop_id = target_shop_id
    and q.created_at > pg_catalog.now() - interval '24 hours';
  if recent >= 200 then
    raise exception 'Too many quick sales were recorded today' using errcode = 'SF018';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('orders:' || target_shop_id::text));

  /* First pass: lock the variants, check stock, add up the price from the database */
  for line in
    select
      v.id as variant_id,
      coalesce(v.price_minor, p.price_minor) as unit_price,
      (e.item ->> 'quantity')::integer as qty
    from pg_catalog.jsonb_array_elements(item_list) as e(item)
    join public.product_variants v on v.id = (e.item ->> 'variant_id')::uuid
    join public.products p on p.id = v.product_id
    where v.shop_id = target_shop_id
      and v.is_active
      and p.status in ('active', 'draft')
    order by v.id
    for update of v
  loop
    valid_count := valid_count + 1;

    select coalesce(pg_catalog.sum(m.quantity_change), 0) into on_hand
    from public.stock_movements m
    where m.variant_id = line.variant_id;

    if on_hand < line.qty then
      raise exception 'Not enough stock' using errcode = 'SF001', detail = line.variant_id::text;
    end if;

    list_total := list_total + line.unit_price::bigint * line.qty;
  end loop;

  if valid_count <> line_count then
    raise exception 'One of the items is not available' using errcode = 'SF002';
  end if;

  if received_amount_minor > list_total then
    raise exception 'The amount cannot be more than the list price' using errcode = '22023';
  end if;

  if received_amount_minor < list_total
     and (clean_note is null or pg_catalog.char_length(clean_note) < 3) then
    raise exception 'Please say why the amount is lower than the list price' using errcode = '22023';
  end if;

  insert into public.quick_sales (
    shop_id, sale_date, method, list_total_minor, received_minor, note, created_by
  )
  values (
    target_shop_id, today_nairobi, sale_method, list_total, received_amount_minor,
    clean_note, (select auth.uid())
  )
  returning id into new_sale;

  /* Second pass: take the stock and write the items */
  for line in
    select
      v.id as variant_id,
      v.product_id,
      v.size,
      v.colour,
      v.shade,
      v.volume_ml,
      coalesce(v.price_minor, p.price_minor) as unit_price,
      p.name as product_name,
      (e.item ->> 'quantity')::integer as qty
    from pg_catalog.jsonb_array_elements(item_list) as e(item)
    join public.product_variants v on v.id = (e.item ->> 'variant_id')::uuid
    join public.products p on p.id = v.product_id
    where v.shop_id = target_shop_id
      and v.is_active
      and p.status in ('active', 'draft')
    order by v.id
  loop
    new_movement := pg_catalog.gen_random_uuid();

    insert into public.stock_movements (
      id, shop_id, variant_id, quantity_change, reason, note, created_by, created_at
    )
    values (
      new_movement, target_shop_id, line.variant_id, -line.qty, 'sale',
      'quick sale', (select auth.uid()), pg_catalog.now()
    );

    label := coalesce(
      nullif(
        pg_catalog.concat_ws(
          ' / ', line.size, line.colour, line.shade,
          case when line.volume_ml is not null then line.volume_ml::text || ' ml' end
        ),
        ''
      ),
      'Standard'
    );

    insert into public.quick_sale_items (
      quick_sale_id, shop_id, product_id, variant_id, product_name, variant_label,
      quantity, unit_price_minor, stock_movement_id
    )
    values (
      new_sale, target_shop_id, line.product_id, line.variant_id, line.product_name, label,
      line.qty, line.unit_price, new_movement
    );
  end loop;

  return new_sale;
end;
$$;

create function public.void_quick_sale(target_quick_sale_id uuid, void_note text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  found_sale public.quick_sales%rowtype;
  clean text := pg_catalog.btrim(coalesce(void_note, ''));
  locked date;
begin
  if target_quick_sale_id is null then
    raise exception 'Only the owner can cancel a quick sale' using errcode = '42501';
  end if;

  select * into found_sale
  from public.quick_sales q
  where q.id = target_quick_sale_id;

  if not found
     or not coalesce(public.has_shop_role(found_sale.shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can cancel a quick sale' using errcode = '42501';
  end if;

  if pg_catalog.char_length(clean) < 3 or pg_catalog.char_length(clean) > 200 then
    raise exception 'Please give a reason' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || found_sale.shop_id::text));

  select * into found_sale
  from public.quick_sales q
  where q.id = target_quick_sale_id
  for update;

  if found_sale.voided_at is not null then
    raise exception 'That quick sale was already cancelled' using errcode = 'SF017';
  end if;

  if found_sale.method = 'cash' then
    locked := public.cash_locked_through(found_sale.shop_id);
    if locked is not null and found_sale.sale_date <= locked then
      raise exception 'Cash for this day is already counted' using errcode = 'SF019';
    end if;
  end if;

  insert into public.stock_movements (
    id, shop_id, variant_id, quantity_change, reason, note, reverses_id, created_by, created_at
  )
  select
    pg_catalog.gen_random_uuid(), i.shop_id, i.variant_id, -m.quantity_change,
    'reversal', 'quick sale cancelled', m.id, (select auth.uid()), pg_catalog.now()
  from public.quick_sale_items i
  join public.stock_movements m on m.id = i.stock_movement_id
  where i.quick_sale_id = found_sale.id;

  update public.quick_sales
  set voided_at = pg_catalog.now(),
      voided_by = (select auth.uid()),
      void_reason = clean
  where id = found_sale.id;

  return true;
end;
$$;

/* ---------- Cash up ---------- */

create function public.get_cash_up_preview(target_shop_id uuid, cash_up_day date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  prev public.cash_ups%rowtype;
  is_first boolean;
  from_day date;
  opening bigint;
  figures jsonb;
begin
  if target_shop_id is null
     or not coalesce(public.has_shop_role(target_shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can do a cash up' using errcode = '42501';
  end if;

  if cash_up_day is null or cash_up_day > today_nairobi or cash_up_day < today_nairobi - 7 then
    raise exception 'Please choose a valid day' using errcode = '22023';
  end if;

  select * into prev
  from public.cash_ups c
  where c.shop_id = target_shop_id and c.voided_at is null
  order by c.up_to_date desc
  limit 1;
  is_first := not found;

  if is_first then
    from_day := cash_up_day;
    opening := 0;
  else
    if cash_up_day <= prev.up_to_date then
      raise exception 'That day is already counted' using errcode = 'SF020';
    end if;
    from_day := prev.up_to_date + 1;
    opening := prev.next_float_minor;
  end if;

  figures := public.cash_up_figures(target_shop_id, from_day, cash_up_day);

  return figures || pg_catalog.jsonb_build_object(
    'from_date', from_day,
    'up_to_date', cash_up_day,
    'first_cash_up', is_first,
    'opening_float_minor', opening,
    'expected_minor',
      opening
      + (figures ->> 'cash_orders_minor')::bigint
      + (figures ->> 'cash_quick_minor')::bigint
      - (figures ->> 'cash_expenses_minor')::bigint
  );
end;
$$;

create function public.confirm_cash_up(
  target_shop_id uuid,
  cash_up_day date,
  new_counted_minor bigint,
  new_taken_out_minor bigint,
  difference_note text,
  typed_float_minor bigint
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  clean_note text := nullif(pg_catalog.btrim(coalesce(difference_note, '')), '');
  prev public.cash_ups%rowtype;
  is_first boolean;
  from_day date;
  opening bigint;
  figures jsonb;
  orders_cash bigint;
  quick_cash bigint;
  expense_cash bigint;
  expected bigint;
  diff bigint;
  new_id uuid;
begin
  if target_shop_id is null
     or not coalesce(public.has_shop_role(target_shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can do a cash up' using errcode = '42501';
  end if;

  if cash_up_day is null
     or cash_up_day > today_nairobi
     or cash_up_day < today_nairobi - 7
     or new_counted_minor is null
     or new_counted_minor < 0
     or new_counted_minor > 100000000000
     or new_taken_out_minor is null
     or new_taken_out_minor < 0
     or new_taken_out_minor > new_counted_minor then
    raise exception 'Please check the day and the amounts' using errcode = '22023';
  end if;

  if clean_note is not null and pg_catalog.char_length(clean_note) > 200 then
    raise exception 'That note is too long' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || target_shop_id::text));

  select * into prev
  from public.cash_ups c
  where c.shop_id = target_shop_id and c.voided_at is null
  order by c.up_to_date desc
  limit 1;
  is_first := not found;

  if is_first then
    if typed_float_minor is null or typed_float_minor < 0 or typed_float_minor > 100000000000 then
      raise exception 'Please type the cash you started with' using errcode = '22023';
    end if;
    from_day := cash_up_day;
    opening := typed_float_minor;
  else
    if cash_up_day <= prev.up_to_date then
      raise exception 'That day is already counted' using errcode = 'SF020';
    end if;
    from_day := prev.up_to_date + 1;
    opening := prev.next_float_minor;
  end if;

  figures := public.cash_up_figures(target_shop_id, from_day, cash_up_day);
  orders_cash := (figures ->> 'cash_orders_minor')::bigint;
  quick_cash := (figures ->> 'cash_quick_minor')::bigint;
  expense_cash := (figures ->> 'cash_expenses_minor')::bigint;
  expected := opening + orders_cash + quick_cash - expense_cash;
  diff := new_counted_minor - expected;

  if diff <> 0 and (clean_note is null or pg_catalog.char_length(clean_note) < 3) then
    raise exception 'Please explain the difference' using errcode = '22023';
  end if;

  insert into public.cash_ups (
    shop_id, up_to_date, from_date, opening_float_minor, cash_orders_minor, cash_quick_minor,
    cash_expenses_minor, expected_minor, counted_minor, difference_minor, taken_out_minor,
    next_float_minor, note, created_by
  )
  values (
    target_shop_id, cash_up_day, from_day, opening, orders_cash, quick_cash,
    expense_cash, expected, new_counted_minor, diff, new_taken_out_minor,
    new_counted_minor - new_taken_out_minor, clean_note, (select auth.uid())
  )
  returning id into new_id;

  return pg_catalog.jsonb_build_object(
    'id', new_id,
    'expected_minor', expected,
    'counted_minor', new_counted_minor,
    'difference_minor', diff,
    'next_float_minor', new_counted_minor - new_taken_out_minor
  );
end;
$$;

create function public.void_cash_up(target_cash_up_id uuid, void_note text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  found_up public.cash_ups%rowtype;
  latest_day date;
  clean text := pg_catalog.btrim(coalesce(void_note, ''));
begin
  if target_cash_up_id is null then
    raise exception 'Only the owner can cancel a cash up' using errcode = '42501';
  end if;

  select * into found_up
  from public.cash_ups c
  where c.id = target_cash_up_id;

  if not found
     or not coalesce(public.has_shop_role(found_up.shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can cancel a cash up' using errcode = '42501';
  end if;

  if pg_catalog.char_length(clean) < 3 or pg_catalog.char_length(clean) > 200 then
    raise exception 'Please give a reason' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || found_up.shop_id::text));

  select * into found_up
  from public.cash_ups c
  where c.id = target_cash_up_id
  for update;

  if found_up.voided_at is not null then
    raise exception 'That cash up was already cancelled' using errcode = 'SF017';
  end if;

  latest_day := public.cash_locked_through(found_up.shop_id);
  if found_up.up_to_date is distinct from latest_day then
    raise exception 'Only the latest cash up can be cancelled' using errcode = '22023';
  end if;

  update public.cash_ups
  set voided_at = pg_catalog.now(),
      voided_by = (select auth.uid()),
      void_reason = clean
  where id = found_up.id;

  return true;
end;
$$;

/* ---------- Existing cash writers, now refusing locked days ---------- */

create or replace function public.mark_order_paid_cash(target_order_id uuid, received_minor bigint)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  ord public.orders%rowtype;
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  locked date;
begin
  if target_order_id is null then
    raise exception 'You are not on this shop team' using errcode = '42501';
  end if;

  select * into ord
  from public.orders o
  where o.id = target_order_id;

  if not found or not coalesce(public.is_shop_member(ord.shop_id), false) then
    raise exception 'You are not on this shop team' using errcode = '42501';
  end if;

  if received_minor is null or received_minor <= 0 or received_minor > 100000000000 then
    raise exception 'Please enter the cash you received' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || ord.shop_id::text));

  locked := public.cash_locked_through(ord.shop_id);
  if locked is not null and today_nairobi <= locked then
    raise exception 'Cash for this day is already counted' using errcode = 'SF019';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('orders:' || ord.shop_id::text));

  select * into ord
  from public.orders o
  where o.id = target_order_id
  for update;

  if ord.status <> 'awaiting_payment' then
    raise exception 'This order cannot take a payment' using errcode = 'SF008';
  end if;

  if received_minor is distinct from ord.total_minor then
    raise exception 'The amount does not match the order total' using errcode = 'SF009';
  end if;

  update public.payments
  set status = 'rejected',
      decided_at = pg_catalog.now(),
      decided_by = (select auth.uid())
  where order_id = ord.id and status = 'pending';

  update public.orders
  set status = 'paid',
      paid_method = 'cash',
      paid_at = pg_catalog.now(),
      paid_by = (select auth.uid())
  where id = ord.id;

  return true;
end;
$$;

create or replace function public.add_expense(
  target_shop_id uuid,
  new_category public.expense_category,
  new_amount_minor bigint,
  new_spent_on date,
  new_source public.expense_source,
  new_note text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  clean_note text := nullif(pg_catalog.btrim(coalesce(new_note, '')), '');
  recent integer;
  locked date;
  new_id uuid;
begin
  if target_shop_id is null
     or not coalesce(public.has_shop_role(target_shop_id, array['owner', 'manager']::public.shop_role[]), false) then
    raise exception 'Only the owner or a manager can add expenses' using errcode = '42501';
  end if;

  if new_category = 'staff_pay'
     and not coalesce(public.has_shop_role(target_shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can record staff pay' using errcode = '42501';
  end if;

  if new_category is null
     or new_source is null
     or new_amount_minor is null
     or new_amount_minor < 1
     or new_amount_minor > 100000000
     or new_spent_on is null
     or new_spent_on > today_nairobi
     or new_spent_on < today_nairobi - 7 then
    raise exception 'Please check the amount and the date' using errcode = '22023';
  end if;

  if clean_note is not null and pg_catalog.char_length(clean_note) > 200 then
    raise exception 'That note is too long' using errcode = '22023';
  end if;

  if new_category = 'other' and (clean_note is null or pg_catalog.char_length(clean_note) < 3) then
    raise exception 'Please say what this expense was' using errcode = '22023';
  end if;

  if new_source = 'cash' then
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || target_shop_id::text));
    locked := public.cash_locked_through(target_shop_id);
    if locked is not null and new_spent_on <= locked then
      raise exception 'Cash for this day is already counted' using errcode = 'SF019';
    end if;
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('expenses:' || target_shop_id::text));

  select pg_catalog.count(*) into recent
  from public.expenses e
  where e.shop_id = target_shop_id
    and e.created_at > pg_catalog.now() - interval '24 hours';

  if recent >= 200 then
    raise exception 'Too many expenses were added today' using errcode = 'SF016';
  end if;

  insert into public.expenses (shop_id, category, amount_minor, spent_on, paid_from, note, created_by)
  values (target_shop_id, new_category, new_amount_minor, new_spent_on, new_source, clean_note, (select auth.uid()))
  returning id into new_id;

  return new_id;
end;
$$;

create or replace function public.void_expense(target_expense_id uuid, void_note text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  found_expense public.expenses%rowtype;
  clean text := pg_catalog.btrim(coalesce(void_note, ''));
  locked date;
begin
  if target_expense_id is null then
    raise exception 'Only the owner can cancel an expense' using errcode = '42501';
  end if;

  select * into found_expense
  from public.expenses e
  where e.id = target_expense_id;

  if not found
     or not coalesce(public.has_shop_role(found_expense.shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can cancel an expense' using errcode = '42501';
  end if;

  if pg_catalog.char_length(clean) < 3 or pg_catalog.char_length(clean) > 200 then
    raise exception 'Please give a reason' using errcode = '22023';
  end if;

  if found_expense.paid_from = 'cash' then
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || found_expense.shop_id::text));
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('expenses:' || found_expense.shop_id::text));

  select * into found_expense
  from public.expenses e
  where e.id = target_expense_id
  for update;

  if found_expense.voided_at is not null then
    raise exception 'That expense was already cancelled' using errcode = 'SF017';
  end if;

  if found_expense.paid_from = 'cash' then
    locked := public.cash_locked_through(found_expense.shop_id);
    if locked is not null and found_expense.spent_on <= locked then
      raise exception 'Cash for this day is already counted' using errcode = 'SF019';
    end if;
  end if;

  update public.expenses
  set voided_at = pg_catalog.now(),
      voided_by = (select auth.uid()),
      void_reason = clean
  where id = found_expense.id;

  return true;
end;
$$;

/* ---------- Daily summary with quick sales and the closed flag ---------- */

create or replace function public.get_daily_summary(target_shop_id uuid, summary_date date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  is_owner boolean := coalesce(public.has_shop_role(target_shop_id, array['owner']::public.shop_role[]), false);
  sales jsonb;
  quick jsonb;
  spend jsonb;
  by_category jsonb;
  sales_total bigint;
  quick_total bigint;
  spend_total bigint;
  locked date;
begin
  if target_shop_id is null
     or not coalesce(public.has_shop_role(target_shop_id, array['owner', 'manager']::public.shop_role[]), false) then
    raise exception 'Only the owner or a manager can see this' using errcode = '42501';
  end if;

  if summary_date is null
     or summary_date > today_nairobi
     or summary_date < today_nairobi - 400 then
    raise exception 'Please choose a valid date' using errcode = '22023';
  end if;

  select
    pg_catalog.jsonb_build_object(
      'orders_count', pg_catalog.count(*),
      'mpesa_minor', coalesce(pg_catalog.sum(o.total_minor) filter (where o.paid_method = 'mpesa'), 0)::bigint,
      'cash_minor', coalesce(pg_catalog.sum(o.total_minor) filter (where o.paid_method = 'cash'), 0)::bigint,
      'total_minor', coalesce(pg_catalog.sum(o.total_minor), 0)::bigint
    ),
    coalesce(pg_catalog.sum(o.total_minor), 0)::bigint
  into sales, sales_total
  from public.orders o
  where o.shop_id = target_shop_id
    and o.status in ('paid', 'completed')
    and o.paid_at is not null
    and (o.paid_at at time zone 'Africa/Nairobi')::date = summary_date;

  select
    pg_catalog.jsonb_build_object(
      'count', pg_catalog.count(*),
      'mpesa_minor', coalesce(pg_catalog.sum(q.received_minor) filter (where q.method = 'mpesa'), 0)::bigint,
      'cash_minor', coalesce(pg_catalog.sum(q.received_minor) filter (where q.method = 'cash'), 0)::bigint,
      'total_minor', coalesce(pg_catalog.sum(q.received_minor), 0)::bigint,
      'discount_minor', coalesce(pg_catalog.sum(q.list_total_minor - q.received_minor), 0)::bigint
    ),
    coalesce(pg_catalog.sum(q.received_minor), 0)::bigint
  into quick, quick_total
  from public.quick_sales q
  where q.shop_id = target_shop_id
    and q.sale_date = summary_date
    and q.voided_at is null;

  select
    pg_catalog.jsonb_build_object(
      'total_minor', coalesce(pg_catalog.sum(e.amount_minor), 0)::bigint,
      'cash_minor', coalesce(pg_catalog.sum(e.amount_minor) filter (where e.paid_from = 'cash'), 0)::bigint,
      'mpesa_minor', coalesce(pg_catalog.sum(e.amount_minor) filter (where e.paid_from = 'mpesa'), 0)::bigint
    ),
    coalesce(pg_catalog.sum(e.amount_minor), 0)::bigint
  into spend, spend_total
  from public.expenses e
  where e.shop_id = target_shop_id
    and e.spent_on = summary_date
    and e.voided_at is null
    and (is_owner or e.category <> 'staff_pay');

  select coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object('category', c.category::text, 'total_minor', c.total)
      order by c.category::text
    ),
    '[]'::jsonb
  )
  into by_category
  from (
    select e.category, pg_catalog.sum(e.amount_minor)::bigint as total
    from public.expenses e
    where e.shop_id = target_shop_id
      and e.spent_on = summary_date
      and e.voided_at is null
      and (is_owner or e.category <> 'staff_pay')
    group by e.category
  ) c;

  locked := public.cash_locked_through(target_shop_id);

  return pg_catalog.jsonb_build_object(
    'date', summary_date,
    'sales', sales,
    'quick_sales', quick,
    'expenses', spend || pg_catalog.jsonb_build_object('by_category', by_category),
    'net_minor', sales_total + quick_total - spend_total,
    'includes_staff_pay', is_owner,
    'day_closed', locked is not null and summary_date <= locked
  );
end;
$$;

/* ---------- Permissions for the new public functions ---------- */

revoke all on function public.list_sellable_variants(uuid) from public, anon;
revoke all on function public.add_quick_sale(uuid, jsonb, public.payment_method, bigint, text) from public, anon;
revoke all on function public.void_quick_sale(uuid, text) from public, anon;
revoke all on function public.get_cash_up_preview(uuid, date) from public, anon;
revoke all on function public.confirm_cash_up(uuid, date, bigint, bigint, text, bigint) from public, anon;
revoke all on function public.void_cash_up(uuid, text) from public, anon;

grant execute on function public.list_sellable_variants(uuid) to authenticated;
grant execute on function public.add_quick_sale(uuid, jsonb, public.payment_method, bigint, text) to authenticated;
grant execute on function public.void_quick_sale(uuid, text) to authenticated;
grant execute on function public.get_cash_up_preview(uuid, date) to authenticated;
grant execute on function public.confirm_cash_up(uuid, date, bigint, bigint, text, bigint) to authenticated;
grant execute on function public.void_cash_up(uuid, text) to authenticated;
