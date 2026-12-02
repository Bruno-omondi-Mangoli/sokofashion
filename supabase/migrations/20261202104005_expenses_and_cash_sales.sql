/*
  Chunk 35: cash payments, expenses and the daily summary (D092, D093).
  Orders remember how, when and by whom they were paid. Expenses are never deleted,
  only cancelled with a reason. Staff pay is for the owner only.
*/

create type public.payment_method as enum ('mpesa', 'cash');
create type public.expense_category as enum ('stock_purchase', 'transport', 'rent', 'airtime', 'staff_pay', 'other');
create type public.expense_source as enum ('cash', 'mpesa');

alter table public.orders
  add column paid_method public.payment_method,
  add column paid_at timestamptz,
  add column paid_by uuid;

/* Orders paid before this chunk were all paid by M-Pesa */
update public.orders o
set paid_method = 'mpesa',
    paid_at = coalesce(
      (select max(p.decided_at) from public.payments p where p.order_id = o.id and p.status = 'confirmed'),
      o.updated_at
    )
where o.status in ('paid', 'completed')
  and o.paid_at is null;

alter table public.orders
  add constraint orders_paid_columns check (
    (paid_method is null) = (paid_at is null)
    and (paid_by is null or paid_at is not null)
  );

create index orders_shop_paid_idx on public.orders (shop_id, paid_at) where paid_at is not null;

create table public.expenses (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops (id),
  category public.expense_category not null,
  amount_minor bigint not null check (amount_minor between 1 and 100000000),
  spent_on date not null,
  paid_from public.expense_source not null,
  note text check (note is null or char_length(note) between 1 and 200),
  created_by uuid,
  created_at timestamptz not null default now(),
  voided_at timestamptz,
  voided_by uuid,
  void_reason text check (void_reason is null or char_length(void_reason) between 3 and 200),
  check ((voided_at is null) = (void_reason is null))
);

create index expenses_shop_day_idx on public.expenses (shop_id, spent_on);
create index expenses_shop_created_idx on public.expenses (shop_id, created_at);

alter table public.expenses enable row level security;

/* The owner reads everything. A manager reads everything except staff pay. Attendants read nothing. */
create policy "owners and managers can read their shop expenses"
  on public.expenses for select to authenticated
  using (
    public.has_shop_role(shop_id, array['owner']::public.shop_role[])
    or (
      public.has_shop_role(shop_id, array['manager']::public.shop_role[])
      and category <> 'staff_pay'
    )
  );

revoke all on public.expenses from anon, authenticated;
grant select on public.expenses to authenticated;

/* M-Pesa confirmation now also records how, when and by whom the order was paid */
create or replace function public.confirm_payment(target_payment_id uuid, received_minor bigint)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  pay public.payments%rowtype;
  ord public.orders%rowtype;
begin
  if target_payment_id is null then
    raise exception 'You are not on this shop team' using errcode = '42501';
  end if;

  select * into pay
  from public.payments p
  where p.id = target_payment_id;

  if not found or not coalesce(public.is_shop_member(pay.shop_id), false) then
    raise exception 'You are not on this shop team' using errcode = '42501';
  end if;

  if received_minor is null or received_minor <= 0 or received_minor > 100000000000 then
    raise exception 'Please enter the amount from the M-Pesa message' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('orders:' || pay.shop_id::text));

  select * into pay
  from public.payments p
  where p.id = target_payment_id
  for update;

  if pay.status <> 'pending' then
    raise exception 'That payment was already decided' using errcode = 'SF014';
  end if;

  select * into ord
  from public.orders o
  where o.id = pay.order_id
  for update;

  if ord.status <> 'awaiting_payment' then
    raise exception 'This order cannot take a payment' using errcode = 'SF008';
  end if;

  if received_minor <> ord.total_minor then
    raise exception 'The amount does not match the order total' using errcode = 'SF009';
  end if;

  update public.payments
  set status = 'confirmed',
      amount_minor = received_minor,
      decided_at = pg_catalog.now(),
      decided_by = (select auth.uid())
  where id = pay.id;

  update public.orders
  set status = 'paid',
      paid_method = 'mpesa',
      paid_at = pg_catalog.now(),
      paid_by = (select auth.uid())
  where id = ord.id;

  return true;
end;
$function$;

revoke all on function public.confirm_payment(uuid, bigint) from public, anon, authenticated;
grant execute on function public.confirm_payment(uuid, bigint) to authenticated;

/* Any team member marks an order paid in cash by typing the cash received. Only the exact total counts. */
create or replace function public.mark_order_paid_cash(target_order_id uuid, received_minor bigint)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  ord public.orders%rowtype;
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
$function$;

revoke all on function public.mark_order_paid_cash(uuid, bigint) from public, anon, authenticated;
grant execute on function public.mark_order_paid_cash(uuid, bigint) to authenticated;

/* Owners and managers add expenses. Staff pay is for the owner only. Dates run from 7 days back to today in Kenyan time. */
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
as $function$
declare
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  clean_note text := nullif(pg_catalog.btrim(coalesce(new_note, '')), '');
  recent integer;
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
$function$;

revoke all on function public.add_expense(uuid, public.expense_category, bigint, date, public.expense_source, text) from public, anon, authenticated;
grant execute on function public.add_expense(uuid, public.expense_category, bigint, date, public.expense_source, text) to authenticated;

/* Only the owner cancels an expense, with a reason. The row stays for the record. */
create or replace function public.void_expense(target_expense_id uuid, void_note text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  found_expense public.expenses%rowtype;
  clean text := pg_catalog.btrim(coalesce(void_note, ''));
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

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('expenses:' || found_expense.shop_id::text));

  select * into found_expense
  from public.expenses e
  where e.id = target_expense_id
  for update;

  if found_expense.voided_at is not null then
    raise exception 'That expense was already cancelled' using errcode = 'SF017';
  end if;

  update public.expenses
  set voided_at = pg_catalog.now(),
      voided_by = (select auth.uid()),
      void_reason = clean
  where id = found_expense.id;

  return true;
end;
$function$;

revoke all on function public.void_expense(uuid, text) from public, anon, authenticated;
grant execute on function public.void_expense(uuid, text) to authenticated;

/* One day of money for the owner or a manager, in Kenyan time. A manager never sees staff pay, and the answer says so. */
create or replace function public.get_daily_summary(target_shop_id uuid, summary_date date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  is_owner boolean := coalesce(public.has_shop_role(target_shop_id, array['owner']::public.shop_role[]), false);
  sales jsonb;
  spend jsonb;
  by_category jsonb;
  sales_total bigint;
  spend_total bigint;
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

  return pg_catalog.jsonb_build_object(
    'date', summary_date,
    'sales', sales,
    'expenses', spend || pg_catalog.jsonb_build_object('by_category', by_category),
    'net_minor', sales_total - spend_total,
    'includes_staff_pay', is_owner
  );
end;
$function$;

revoke all on function public.get_daily_summary(uuid, date) from public, anon, authenticated;
grant execute on function public.get_daily_summary(uuid, date) to authenticated;
