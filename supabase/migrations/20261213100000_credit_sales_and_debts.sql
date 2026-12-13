/*
  Chunk 39: credit sales and customer debts (D103, D104).
  New tables: credit_sales, credit_sale_items, debt_payments. Nobody reads or writes them directly.
  Replaced functions: cash_up_figures, get_cash_up_preview, confirm_cash_up, submit_closing_count
  and get_closing_count_report, so debt payments reach the cash up and the closing count.
*/

alter table public.shops
  add column credit_limit_minor bigint not null default 0
  constraint shops_credit_limit_range check (credit_limit_minor >= 0 and credit_limit_minor <= 100000000000);

alter table public.cash_ups
  add column cash_debt_minor bigint not null default 0;

/* The stored expected cash now includes cash debt payments */
alter table public.cash_ups drop constraint cash_ups_expected;
alter table public.cash_ups
  add constraint cash_ups_expected check (
    expected_minor = opening_float_minor + cash_orders_minor + cash_quick_minor + cash_debt_minor - cash_expenses_minor
  );

create table public.credit_sales (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops(id),
  customer_name text not null,
  customer_phone text not null,
  sale_date date not null,
  due_date date not null,
  list_total_minor bigint not null,
  note text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  voided_at timestamptz,
  voided_by uuid references auth.users(id) on delete set null,
  void_reason text,
  written_off_at timestamptz,
  written_off_by uuid references auth.users(id) on delete set null,
  write_off_reason text,
  constraint credit_sales_id_shop_key unique (id, shop_id),
  constraint credit_sales_name_check check (char_length(customer_name) between 2 and 60),
  constraint credit_sales_phone_check check (customer_phone ~ '^254[0-9]{9}$'),
  constraint credit_sales_total_check check (list_total_minor between 1 and 100000000000),
  constraint credit_sales_note_check check (note is null or char_length(note) between 1 and 200),
  constraint credit_sales_due_check check (due_date >= sale_date),
  constraint credit_sales_void_pair check ((voided_at is null) = (void_reason is null)),
  constraint credit_sales_void_reason_check check (void_reason is null or char_length(void_reason) between 3 and 200),
  constraint credit_sales_off_pair check ((written_off_at is null) = (write_off_reason is null)),
  constraint credit_sales_off_reason_check check (write_off_reason is null or char_length(write_off_reason) between 3 and 200),
  constraint credit_sales_not_both check (voided_at is null or written_off_at is null)
);

create table public.credit_sale_items (
  id uuid primary key default gen_random_uuid(),
  credit_sale_id uuid not null,
  shop_id uuid not null references public.shops(id),
  product_id uuid not null references public.products(id),
  variant_id uuid not null references public.product_variants(id),
  product_name text not null,
  variant_label text not null,
  quantity smallint not null,
  unit_price_minor integer not null,
  stock_movement_id uuid not null references public.stock_movements(id),
  constraint credit_sale_items_quantity_check check (quantity between 1 and 50),
  constraint credit_sale_items_price_check check (unit_price_minor between 0 and 100000000),
  constraint credit_sale_items_unique unique (credit_sale_id, variant_id),
  constraint credit_sale_items_sale_fk foreign key (credit_sale_id, shop_id) references public.credit_sales(id, shop_id)
);

create table public.debt_payments (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops(id),
  credit_sale_id uuid not null,
  method public.payment_method not null,
  amount_minor bigint not null,
  pay_date date not null,
  reverses_id uuid references public.debt_payments(id),
  reason text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  constraint debt_payments_sale_fk foreign key (credit_sale_id, shop_id) references public.credit_sales(id, shop_id),
  constraint debt_payments_amount_check check (amount_minor <> 0 and abs(amount_minor) <= 100000000000),
  constraint debt_payments_sign check (
    (reverses_id is null and amount_minor > 0) or (reverses_id is not null and amount_minor < 0)
  ),
  constraint debt_payments_reason check (
    (reverses_id is null and reason is null)
    or (reverses_id is not null and char_length(reason) between 3 and 200)
  ),
  constraint debt_payments_reverses_once unique (reverses_id)
);

create index credit_sales_shop_due_idx on public.credit_sales (shop_id, due_date);
create index credit_sales_shop_phone_idx on public.credit_sales (shop_id, customer_phone);
create index credit_sale_items_sale_idx on public.credit_sale_items (credit_sale_id);
create index debt_payments_sale_idx on public.debt_payments (credit_sale_id);
create index debt_payments_shop_day_idx on public.debt_payments (shop_id, pay_date);

alter table public.credit_sales enable row level security;
alter table public.credit_sale_items enable row level security;
alter table public.debt_payments enable row level security;

revoke all on table public.credit_sales from public, anon, authenticated;
revoke all on table public.credit_sale_items from public, anon, authenticated;
revoke all on table public.debt_payments from public, anon, authenticated;

/* Internal helper: what a credit sale has been paid so far. Nobody outside can run it. */
create function public.credit_sale_paid(target_credit_sale_id uuid)
returns bigint
language sql
stable
security definer
set search_path = ''
as $function$
  select coalesce(pg_catalog.sum(p.amount_minor), 0)::bigint
  from public.debt_payments p
  where p.credit_sale_id = target_credit_sale_id;
$function$;

revoke all on function public.credit_sale_paid(uuid) from public, anon, authenticated;

create function public.set_shop_credit_limit(target_shop_id uuid, new_limit_minor bigint)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if target_shop_id is null
     or not coalesce(public.has_shop_role(target_shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can change this' using errcode = '42501';
  end if;

  if new_limit_minor is null or new_limit_minor < 0 or new_limit_minor > 100000000000 then
    raise exception 'Please check the amount' using errcode = '22023';
  end if;

  update public.shops s
  set credit_limit_minor = new_limit_minor
  where s.id = target_shop_id;

  return true;
end;
$function$;

create function public.add_credit_sale(
  target_shop_id uuid,
  item_list jsonb,
  new_customer_name text,
  new_customer_phone text,
  new_due_date date,
  paid_now_minor bigint,
  paid_now_method public.payment_method,
  sale_note text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  clean_note text := nullif(pg_catalog.btrim(coalesce(sale_note, '')), '');
  clean_name text := nullif(pg_catalog.btrim(coalesce(new_customer_name, '')), '');
  raw_phone text := pg_catalog.regexp_replace(coalesce(new_customer_phone, ''), '[ -]', '', 'g');
  clean_phone text;
  paid_now bigint := coalesce(paid_now_minor, 0);
  shop_limit bigint;
  open_owed bigint;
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

  if clean_name is null or pg_catalog.char_length(clean_name) < 2 or pg_catalog.char_length(clean_name) > 60 then
    raise exception 'Please check the customer name' using errcode = '22023';
  end if;

  if raw_phone ~ '^\+?254[17][0-9]{8}$' or raw_phone ~ '^0[17][0-9]{8}$' then
    clean_phone := '254' || pg_catalog.right(raw_phone, 9);
  elsif raw_phone ~ '^[17][0-9]{8}$' then
    clean_phone := '254' || raw_phone;
  else
    raise exception 'Please check the phone number' using errcode = '22023';
  end if;

  if new_due_date is null or new_due_date < today_nairobi or new_due_date > today_nairobi + 180 then
    raise exception 'Please check the due date' using errcode = '22023';
  end if;

  if paid_now < 0 or paid_now > 100000000000 or (paid_now > 0 and paid_now_method is null) then
    raise exception 'Please check the amount paid now' using errcode = '22023';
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

  if paid_now > 0 and paid_now_method = 'cash' then
    locked := public.cash_locked_through(target_shop_id);
    if locked is not null and today_nairobi <= locked then
      raise exception 'Cash for this day is already counted' using errcode = 'SF019';
    end if;
  end if;

  select pg_catalog.count(*) into recent
  from public.credit_sales c
  where c.shop_id = target_shop_id
    and c.created_at > pg_catalog.now() - interval '24 hours';
  if recent >= 100 then
    raise exception 'Too many credit sales were recorded today' using errcode = 'SF022';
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

  if paid_now >= list_total then
    raise exception 'Use a quick sale when the customer pays in full' using errcode = '22023';
  end if;

  select s.credit_limit_minor into shop_limit
  from public.shops s
  where s.id = target_shop_id;

  select coalesce(pg_catalog.sum(c.list_total_minor - public.credit_sale_paid(c.id)), 0)::bigint into open_owed
  from public.credit_sales c
  where c.shop_id = target_shop_id
    and c.customer_phone = clean_phone
    and c.voided_at is null
    and c.written_off_at is null;

  if open_owed + (list_total - paid_now) > coalesce(shop_limit, 0) then
    raise exception 'This would take the customer above the credit limit' using errcode = 'SF023';
  end if;

  insert into public.credit_sales (
    shop_id, customer_name, customer_phone, sale_date, due_date, list_total_minor, note, created_by
  )
  values (
    target_shop_id, clean_name, clean_phone, today_nairobi, new_due_date, list_total,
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
      'credit sale', (select auth.uid()), pg_catalog.now()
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

    insert into public.credit_sale_items (
      credit_sale_id, shop_id, product_id, variant_id, product_name, variant_label,
      quantity, unit_price_minor, stock_movement_id
    )
    values (
      new_sale, target_shop_id, line.product_id, line.variant_id, line.product_name, label,
      line.qty, line.unit_price, new_movement
    );
  end loop;

  if paid_now > 0 then
    insert into public.debt_payments (shop_id, credit_sale_id, method, amount_minor, pay_date, created_by)
    values (target_shop_id, new_sale, paid_now_method, paid_now, today_nairobi, (select auth.uid()));
  end if;

  return new_sale;
end;
$function$;

create function public.add_debt_payment(
  target_credit_sale_id uuid,
  pay_method public.payment_method,
  pay_amount_minor bigint
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  found_sale public.credit_sales%rowtype;
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  locked date;
  recent integer;
  paid bigint;
  new_id uuid;
begin
  if target_credit_sale_id is null then
    raise exception 'You are not on this shop team' using errcode = '42501';
  end if;

  select * into found_sale
  from public.credit_sales c
  where c.id = target_credit_sale_id;

  if not found or not coalesce(public.is_shop_member(found_sale.shop_id), false) then
    raise exception 'You are not on this shop team' using errcode = '42501';
  end if;

  if pay_method is null or pay_amount_minor is null or pay_amount_minor < 1 or pay_amount_minor > 100000000000 then
    raise exception 'Please check the method and the amount' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || found_sale.shop_id::text));

  if pay_method = 'cash' then
    locked := public.cash_locked_through(found_sale.shop_id);
    if locked is not null and today_nairobi <= locked then
      raise exception 'Cash for this day is already counted' using errcode = 'SF019';
    end if;
  end if;

  select * into found_sale
  from public.credit_sales c
  where c.id = target_credit_sale_id
  for update;

  if found_sale.voided_at is not null or found_sale.written_off_at is not null then
    raise exception 'That debt is not open' using errcode = 'SF025';
  end if;

  select pg_catalog.count(*) into recent
  from public.debt_payments p
  where p.shop_id = found_sale.shop_id
    and p.reverses_id is null
    and p.created_at > pg_catalog.now() - interval '24 hours';
  if recent >= 200 then
    raise exception 'Too many payments were recorded today' using errcode = 'SF022';
  end if;

  paid := public.credit_sale_paid(found_sale.id);
  if found_sale.list_total_minor - paid <= 0 then
    raise exception 'That debt is not open' using errcode = 'SF025';
  end if;

  if pay_amount_minor > found_sale.list_total_minor - paid then
    raise exception 'That is more than the customer owes' using errcode = 'SF024';
  end if;

  insert into public.debt_payments (shop_id, credit_sale_id, method, amount_minor, pay_date, created_by)
  values (found_sale.shop_id, found_sale.id, pay_method, pay_amount_minor, today_nairobi, (select auth.uid()))
  returning id into new_id;

  return new_id;
end;
$function$;

create function public.void_debt_payment(target_payment_id uuid, void_note text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  found_payment public.debt_payments%rowtype;
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  clean text := pg_catalog.btrim(coalesce(void_note, ''));
  locked date;
begin
  if target_payment_id is null then
    raise exception 'Only the owner can reverse a payment' using errcode = '42501';
  end if;

  select * into found_payment
  from public.debt_payments p
  where p.id = target_payment_id;

  if not found
     or not coalesce(public.has_shop_role(found_payment.shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can reverse a payment' using errcode = '42501';
  end if;

  if pg_catalog.char_length(clean) < 3 or pg_catalog.char_length(clean) > 200 then
    raise exception 'Please give a reason' using errcode = '22023';
  end if;

  if found_payment.reverses_id is not null then
    raise exception 'A reversal cannot be reversed' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || found_payment.shop_id::text));

  if exists (select 1 from public.debt_payments r where r.reverses_id = found_payment.id) then
    raise exception 'That payment was already reversed' using errcode = 'SF017';
  end if;

  if found_payment.method = 'cash' then
    locked := public.cash_locked_through(found_payment.shop_id);
    if locked is not null and today_nairobi <= locked then
      raise exception 'Cash for this day is already counted' using errcode = 'SF019';
    end if;
  end if;

  insert into public.debt_payments (
    shop_id, credit_sale_id, method, amount_minor, pay_date, reverses_id, reason, created_by
  )
  values (
    found_payment.shop_id, found_payment.credit_sale_id, found_payment.method,
    -found_payment.amount_minor, today_nairobi, found_payment.id, clean, (select auth.uid())
  );

  return true;
end;
$function$;

create function public.void_credit_sale(target_credit_sale_id uuid, void_note text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  found_sale public.credit_sales%rowtype;
  clean text := pg_catalog.btrim(coalesce(void_note, ''));
begin
  if target_credit_sale_id is null then
    raise exception 'Only the owner can cancel a credit sale' using errcode = '42501';
  end if;

  select * into found_sale
  from public.credit_sales c
  where c.id = target_credit_sale_id;

  if not found
     or not coalesce(public.has_shop_role(found_sale.shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can cancel a credit sale' using errcode = '42501';
  end if;

  if pg_catalog.char_length(clean) < 3 or pg_catalog.char_length(clean) > 200 then
    raise exception 'Please give a reason' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || found_sale.shop_id::text));

  select * into found_sale
  from public.credit_sales c
  where c.id = target_credit_sale_id
  for update;

  if found_sale.voided_at is not null then
    raise exception 'That credit sale was already cancelled' using errcode = 'SF017';
  end if;

  if found_sale.written_off_at is not null then
    raise exception 'That debt is not open' using errcode = 'SF025';
  end if;

  if public.credit_sale_paid(found_sale.id) <> 0 then
    raise exception 'Reverse the payments first' using errcode = 'SF026';
  end if;

  insert into public.stock_movements (
    id, shop_id, variant_id, quantity_change, reason, note, reverses_id, created_by, created_at
  )
  select
    pg_catalog.gen_random_uuid(), i.shop_id, i.variant_id, -m.quantity_change,
    'reversal', 'credit sale cancelled', m.id, (select auth.uid()), pg_catalog.now()
  from public.credit_sale_items i
  join public.stock_movements m on m.id = i.stock_movement_id
  where i.credit_sale_id = found_sale.id;

  update public.credit_sales
  set voided_at = pg_catalog.now(),
      voided_by = (select auth.uid()),
      void_reason = clean
  where id = found_sale.id;

  return true;
end;
$function$;

create function public.write_off_credit_sale(target_credit_sale_id uuid, off_note text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  found_sale public.credit_sales%rowtype;
  clean text := pg_catalog.btrim(coalesce(off_note, ''));
begin
  if target_credit_sale_id is null then
    raise exception 'Only the owner can write off a debt' using errcode = '42501';
  end if;

  select * into found_sale
  from public.credit_sales c
  where c.id = target_credit_sale_id;

  if not found
     or not coalesce(public.has_shop_role(found_sale.shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can write off a debt' using errcode = '42501';
  end if;

  if pg_catalog.char_length(clean) < 3 or pg_catalog.char_length(clean) > 200 then
    raise exception 'Please give a reason' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('cashbook:' || found_sale.shop_id::text));

  select * into found_sale
  from public.credit_sales c
  where c.id = target_credit_sale_id
  for update;

  if found_sale.voided_at is not null
     or found_sale.written_off_at is not null
     or found_sale.list_total_minor - public.credit_sale_paid(found_sale.id) <= 0 then
    raise exception 'That debt is not open' using errcode = 'SF025';
  end if;

  update public.credit_sales
  set written_off_at = pg_catalog.now(),
      written_off_by = (select auth.uid()),
      write_off_reason = clean
  where id = found_sale.id;

  return true;
end;
$function$;

create function public.get_debts(target_shop_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  can_see_phone boolean;
  is_owner boolean;
begin
  if target_shop_id is null or not coalesce(public.is_shop_member(target_shop_id), false) then
    raise exception 'You are not on this shop team' using errcode = '42501';
  end if;

  can_see_phone := coalesce(public.has_shop_role(target_shop_id, array['owner', 'manager']::public.shop_role[]), false);
  is_owner := coalesce(public.has_shop_role(target_shop_id, array['owner']::public.shop_role[]), false);

  return pg_catalog.jsonb_build_object(
    'credit_limit_minor', (select s.credit_limit_minor from public.shops s where s.id = target_shop_id),
    'debts', coalesce((
      select pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object(
          'id', d.id,
          'customer_name', d.customer_name,
          'customer_phone', case when can_see_phone then d.customer_phone else null end,
          'sale_date', d.sale_date,
          'due_date', d.due_date,
          'list_total_minor', d.list_total_minor,
          'paid_minor', d.paid,
          'balance_minor', d.list_total_minor - d.paid,
          'overdue', d.due_date < today_nairobi,
          'items', coalesce((
            select pg_catalog.jsonb_agg(
              pg_catalog.jsonb_build_object(
                'product_name', i.product_name,
                'variant_label', i.variant_label,
                'quantity', i.quantity
              )
              order by i.product_name
            )
            from public.credit_sale_items i
            where i.credit_sale_id = d.id
          ), '[]'::jsonb),
          'payments', case
            when is_owner then coalesce((
              select pg_catalog.jsonb_agg(
                pg_catalog.jsonb_build_object(
                  'id', p.id,
                  'method', p.method::text,
                  'amount_minor', p.amount_minor,
                  'pay_date', p.pay_date,
                  'reversed', exists (select 1 from public.debt_payments r where r.reverses_id = p.id)
                )
                order by p.created_at
              )
              from public.debt_payments p
              where p.credit_sale_id = d.id and p.reverses_id is null
            ), '[]'::jsonb)
            else '[]'::jsonb
          end
        )
        order by d.due_date, d.created_at
      )
      from (
        select c.*, public.credit_sale_paid(c.id) as paid
        from public.credit_sales c
        where c.shop_id = target_shop_id
          and c.voided_at is null
          and c.written_off_at is null
          and c.list_total_minor - public.credit_sale_paid(c.id) > 0
        order by c.due_date, c.created_at
        limit 300
      ) d
    ), '[]'::jsonb)
  );
end;
$function$;

/* Debt payments reach the cash up: a new key in the shared figures */
create or replace function public.cash_up_figures(target_shop_id uuid, from_day date, to_day date)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $function$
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
    'cash_debt_minor', coalesce((
      select pg_catalog.sum(dp.amount_minor)
      from public.debt_payments dp
      where dp.shop_id = target_shop_id
        and dp.method = 'cash'
        and dp.pay_date between from_day and to_day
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
$function$;

create or replace function public.get_cash_up_preview(target_shop_id uuid, cash_up_day date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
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
      + (figures ->> 'cash_debt_minor')::bigint
      - (figures ->> 'cash_expenses_minor')::bigint
  );
end;
$function$;

create or replace function public.confirm_cash_up(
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
as $function$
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
  debt_cash bigint;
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
  debt_cash := (figures ->> 'cash_debt_minor')::bigint;
  expense_cash := (figures ->> 'cash_expenses_minor')::bigint;
  expected := opening + orders_cash + quick_cash + debt_cash - expense_cash;
  diff := new_counted_minor - expected;

  if diff <> 0 and (clean_note is null or pg_catalog.char_length(clean_note) < 3) then
    raise exception 'Please explain the difference' using errcode = '22023';
  end if;

  insert into public.cash_ups (
    shop_id, up_to_date, from_date, opening_float_minor, cash_orders_minor, cash_quick_minor,
    cash_debt_minor, cash_expenses_minor, expected_minor, counted_minor, difference_minor,
    taken_out_minor, next_float_minor, note, created_by
  )
  values (
    target_shop_id, cash_up_day, from_day, opening, orders_cash, quick_cash,
    debt_cash, expense_cash, expected, new_counted_minor, diff,
    new_taken_out_minor, new_counted_minor - new_taken_out_minor, clean_note, (select auth.uid())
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
$function$;

create or replace function public.submit_closing_count(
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
  count_debt_cash bigint;
  expected bigint;
  mpesa_orders bigint;
  mpesa_quick bigint;
  mpesa_debt bigint;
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
  count_debt_cash := (figures ->> 'cash_debt_minor')::bigint;
  expected := opening
    + (figures ->> 'cash_orders_minor')::bigint
    + (figures ->> 'cash_quick_minor')::bigint
    + count_debt_cash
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

  /* Expected M-Pesa: debt payments made by M-Pesa today, reversals included */
  select coalesce(pg_catalog.sum(dp.amount_minor), 0)::bigint into mpesa_debt
  from public.debt_payments dp
  where dp.shop_id = target_shop_id
    and dp.method = 'mpesa'
    and dp.pay_date = today_nairobi;

  expected_mpesa := mpesa_orders + mpesa_quick + mpesa_debt;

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
          + coalesce((
            select pg_catalog.sum(dp.amount_minor)
            from public.debt_payments dp
            where dp.shop_id = c.shop_id
              and dp.method = 'cash'
              and dp.created_at > c.created_at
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
              + coalesce((
                select pg_catalog.sum(dp.amount_minor)
                from public.debt_payments dp
                where dp.shop_id = c.shop_id
                  and dp.method = 'mpesa'
                  and dp.created_at > c.created_at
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

revoke all on function public.set_shop_credit_limit(uuid, bigint) from public, anon;
revoke all on function public.add_credit_sale(uuid, jsonb, text, text, date, bigint, public.payment_method, text) from public, anon;
revoke all on function public.add_debt_payment(uuid, public.payment_method, bigint) from public, anon;
revoke all on function public.void_debt_payment(uuid, text) from public, anon;
revoke all on function public.void_credit_sale(uuid, text) from public, anon;
revoke all on function public.write_off_credit_sale(uuid, text) from public, anon;
revoke all on function public.get_debts(uuid) from public, anon;

grant execute on function public.set_shop_credit_limit(uuid, bigint) to authenticated;
grant execute on function public.add_credit_sale(uuid, jsonb, text, text, date, bigint, public.payment_method, text) to authenticated;
grant execute on function public.add_debt_payment(uuid, public.payment_method, bigint) to authenticated;
grant execute on function public.void_debt_payment(uuid, text) to authenticated;
grant execute on function public.void_credit_sale(uuid, text) to authenticated;
grant execute on function public.write_off_credit_sale(uuid, text) to authenticated;
grant execute on function public.get_debts(uuid) to authenticated;
