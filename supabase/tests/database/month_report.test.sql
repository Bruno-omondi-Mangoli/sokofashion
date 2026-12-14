/*
  Chunk 40: tests that try to break the monthly report (D105).
  Shops: alpha (1111 owner, 2222 manager, 3333 attendant), beta (4444 owner).
  Foreign keys are switched off while the fixtures are inserted, so ids of products, variants and
  stock rows are made up. Table rules still apply.
  Alpha this month: orders O1 M-Pesa 20000 (Dress x2), O2 cash 10000 (Sandals x4), O4 unpaid, O5 cancelled.
  Quick sales: Q1 cash list 8000 received 6000 (Dress x1), Q2 M-Pesa 3000, Q3 cancelled cash 5000 (Dress x6).
  Credit: C1 bought last month 100000 (Dress x4), due before today, paid 5000 cash last month and 30000
  M-Pesa today. C2 today 50000 (Dress x3), paid 10000 cash today. C3 cancelled (Dress x5). C4 60000 written off.
  Expenses: transport 5000 cash, staff pay 20000 M-Pesa, stock purchase 30000 cash, cancelled transport 9999.
  Alpha last month: order O3 M-Pesa 7000 (Dress x9), expense rent 12000.
  Beta: order M-Pesa 99000 this month and a debt of 777000.
*/

begin;

select plan(57);

create schema tests;
grant usage on schema tests to authenticated;

create function tests.d0() returns date language sql as $$ select (now() at time zone 'Africa/Nairobi')::date $$;
create function tests.m0() returns date language sql as $$ select tests.d0() - (extract(day from tests.d0())::int - 1) $$;

create function tests.act(uid text)
returns void
language plpgsql
as $$
begin
  if uid = '' then
    perform set_config('request.jwt.claims', '', true);
  else
    perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  end if;
end;
$$;

create function tests.run(k text, stmt text)
returns void
language plpgsql
as $$
begin
  execute stmt;
  perform set_config('test.' || k, 'ok', true);
exception when others then
  perform set_config('test.' || k, sqlstate, true);
end;
$$;

create function tests.grab(k text, stmt text)
returns void
language plpgsql
as $$
declare
  r text;
begin
  execute stmt into r;
  perform set_config('test.' || k, coalesce(r, ''), true);
exception when others then
  perform set_config('test.' || k, 'ERR ' || sqlstate, true);
end;
$$;

set local session_replication_role = replica;

insert into public.shops (id, slug, name, country_code, currency_code, language, status, created_at, updated_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'alphashop', 'Alpha Shop', 'KE', 'KES', 'en', 'active', now(), now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'betashop', 'Beta Shop', 'KE', 'KES', 'en', 'active', now(), now());

insert into public.shop_members (id, shop_id, user_id, role, is_active, created_at) values
  ('99999999-9999-4999-8999-999999999991', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '11111111-1111-4111-8111-111111111111', 'owner', true, now()),
  ('99999999-9999-4999-8999-999999999992', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '22222222-2222-4222-8222-222222222222', 'manager', true, now()),
  ('99999999-9999-4999-8999-999999999993', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '33333333-3333-4333-8333-333333333333', 'attendant', true, now()),
  ('99999999-9999-4999-8999-999999999994', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', '44444444-4444-4444-8444-444444444444', 'owner', true, now());

insert into public.orders (id, shop_id, reference, status, buyer_name, buyer_phone, delivery_method, delivery_note, currency_code, subtotal_minor, delivery_fee_minor, total_minor, expires_at, paid_method, paid_at) values
  ('f0000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFRP2345', 'paid', 'Buyer One', '254711111101', 'pickup', null, 'KES', 20000, 0, 20000, now() + interval '5 hours', 'mpesa', now()),
  ('f0000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFRP3456', 'paid', 'Buyer Two', '254711111102', 'pickup', null, 'KES', 10000, 0, 10000, now() + interval '5 hours', 'cash', now()),
  ('f0000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFRP4567', 'paid', 'Buyer Three', '254711111103', 'pickup', null, 'KES', 7000, 0, 7000, now() + interval '5 hours', 'mpesa', ((tests.m0() - 5)::timestamp + interval '12 hours') at time zone 'Africa/Nairobi'),
  ('f0000000-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFRP5678', 'awaiting_payment', 'Buyer Four', '254711111104', 'pickup', null, 'KES', 5000, 0, 5000, now() + interval '5 hours', null, null),
  ('f0000000-0000-4000-8000-000000000005', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFRP6789', 'cancelled', 'Buyer Five', '254711111105', 'pickup', null, 'KES', 4000, 0, 4000, now() + interval '5 hours', null, null),
  ('f0000000-0000-4000-8000-000000000006', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'SFRP7892', 'paid', 'Buyer Six', '254711111106', 'pickup', null, 'KES', 99000, 0, 99000, now() + interval '5 hours', 'mpesa', now());

insert into public.order_items (order_id, shop_id, product_id, variant_id, product_name, variant_label, quantity, unit_price_minor) values
  ('f0000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 2, 10000),
  ('f0000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000002', 'c0000001-0000-4000-8000-000000000002', 'Sandals', '40', 4, 2500),
  ('f0000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 9, 1000),
  ('f0000000-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 7, 1000);

insert into public.quick_sales (id, shop_id, sale_date, method, list_total_minor, received_minor, note, voided_at, void_reason) values
  ('a1000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', tests.d0(), 'cash', 8000, 6000, 'Discount given', null, null),
  ('a1000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', tests.d0(), 'mpesa', 3000, 3000, null, null, null),
  ('a1000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', tests.d0(), 'cash', 5000, 5000, null, now(), 'Wrong sale');

insert into public.quick_sale_items (quick_sale_id, shop_id, product_id, variant_id, product_name, variant_label, quantity, unit_price_minor, stock_movement_id) values
  ('a1000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 1, 8000, 'e0000000-0000-4000-8000-000000000001'),
  ('a1000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 6, 1000, 'e0000000-0000-4000-8000-000000000002');

insert into public.credit_sales (id, shop_id, customer_name, customer_phone, sale_date, due_date, list_total_minor, voided_at, void_reason, written_off_at, write_off_reason) values
  ('c5000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Mama Wanjiku', '254712345678', tests.m0() - 5, tests.m0() - 2, 100000, null, null, null, null),
  ('c5000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Baba Otieno', '254722000111', tests.d0(), tests.d0() + 14, 50000, null, null, null, null),
  ('c5000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Wanjiru', '254733000222', tests.d0(), tests.d0() + 7, 20000, now(), 'Cancelled', null, null),
  ('c5000000-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Zawadi', '254744000333', tests.d0(), tests.d0() + 7, 60000, null, null, now(), 'Cannot pay'),
  ('c5000000-0000-4000-8000-000000000005', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'Beta Customer', '254755000444', tests.d0(), tests.d0() + 5, 777000, null, null, null, null);

insert into public.credit_sale_items (credit_sale_id, shop_id, product_id, variant_id, product_name, variant_label, quantity, unit_price_minor, stock_movement_id) values
  ('c5000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 4, 1000, 'e0000000-0000-4000-8000-000000000003'),
  ('c5000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 3, 1000, 'e0000000-0000-4000-8000-000000000004'),
  ('c5000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 5, 1000, 'e0000000-0000-4000-8000-000000000005');

insert into public.debt_payments (shop_id, credit_sale_id, method, amount_minor, pay_date) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c5000000-0000-4000-8000-000000000001', 'mpesa', 30000, tests.d0()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c5000000-0000-4000-8000-000000000001', 'cash', 5000, tests.m0() - 5),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c5000000-0000-4000-8000-000000000002', 'cash', 10000, tests.d0());

insert into public.expenses (shop_id, category, amount_minor, spent_on, paid_from, note, created_at, voided_at, void_reason) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'transport', 5000, tests.d0(), 'cash', null, now(), null, null),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'staff_pay', 20000, tests.d0(), 'mpesa', null, now(), null, null),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'stock_purchase', 30000, tests.d0(), 'cash', null, now(), null, null),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'transport', 9999, tests.d0(), 'cash', null, now(), now(), 'Wrong entry'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'rent', 12000, tests.m0() - 5, 'cash', null, now(), null, null);

set local session_replication_role = origin;

set local role authenticated;

do $body$
declare
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  a2 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2';
  a9 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa9';
  m0 date := tests.m0();
  pm date := (tests.m0() - interval '1 month')::date;
begin
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.grab('own', format($$select public.get_month_report(%L::uuid, %L::date)::text$$, a1, m0));
  perform tests.grab('prev', format($$select public.get_month_report(%L::uuid, %L::date)::text$$, a1, pm));
  perform tests.run('r_null', format($$select public.get_month_report(%L::uuid, null::date)$$, a1));
  perform tests.run('r_future', format($$select public.get_month_report(%L::uuid, %L::date)$$, a1, (m0 + interval '1 month')::date));
  perform tests.run('r_mid', format($$select public.get_month_report(%L::uuid, %L::date)$$, a1, m0 + 1));
  perform tests.run('r_old', format($$select public.get_month_report(%L::uuid, %L::date)$$, a1, (m0 - interval '25 months')::date));
  perform tests.run('r_unknown', format($$select public.get_month_report(%L::uuid, %L::date)$$, a9, m0));

  perform tests.act('22222222-2222-4222-8222-222222222222');
  perform tests.grab('mgr', format($$select public.get_month_report(%L::uuid, %L::date)::text$$, a1, m0));

  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.run('r_att', format($$select public.get_month_report(%L::uuid, %L::date)$$, a1, m0));

  perform tests.act('44444444-4444-4444-8444-444444444444');
  perform tests.run('r_out', format($$select public.get_month_report(%L::uuid, %L::date)$$, a1, m0));
  perform tests.grab('beta', format($$select public.get_month_report(%L::uuid, %L::date)::text$$, a2, m0));
end;
$body$;

reset role;

/* Fixture proof */
select is((select count(*)::int from public.orders where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 5, 'fixture: alpha has five orders');
select is((select count(*)::int from public.expenses where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 5, 'fixture: alpha has five expenses');

/* Permissions */
select is(has_function_privilege('anon', 'public.get_month_report(uuid, date)', 'execute'), false, 'anon cannot read the month report');
select is(has_function_privilege('authenticated', 'public.get_month_report(uuid, date)', 'execute'), true, 'signed in users can run the month report');
select ok((select p.prosecdef and p.proconfig::text like '%search_path%' from pg_proc p where p.oid = 'public.get_month_report(uuid, date)'::regprocedure), 'the report is security definer with a fixed search_path');

/* Refusals */
select is(current_setting('test.r_att'), '42501', 'an attendant cannot read the report');
select is(current_setting('test.r_out'), '42501', 'the owner of another shop cannot read the report');
select is(current_setting('test.r_unknown'), '42501', 'an unknown shop gives the same refusal');
select is(current_setting('test.r_future'), '22023', 'a future month is refused');
select is(current_setting('test.r_mid'), '22023', 'a date that is not the first of a month is refused');
select is(current_setting('test.r_old'), '22023', 'a month more than 24 months back is refused');
select is(current_setting('test.r_null'), '22023', 'a missing month is refused');

/* The owner, this month */
select is(current_setting('test.own')::jsonb #>> '{orders,cash_minor}', '10000', 'owner: cash orders');
select is(current_setting('test.own')::jsonb #>> '{orders,mpesa_minor}', '20000', 'owner: M-Pesa orders without other shops, unpaid or cancelled orders');
select is(current_setting('test.own')::jsonb #>> '{orders,count}', '2', 'owner: two paid orders this month');
select is(current_setting('test.own')::jsonb #>> '{quick_sales,cash_minor}', '6000', 'owner: quick sale cash leaves out the cancelled sale');
select is(current_setting('test.own')::jsonb #>> '{quick_sales,mpesa_minor}', '3000', 'owner: quick sale M-Pesa');
select is(current_setting('test.own')::jsonb #>> '{quick_sales,count}', '2', 'owner: two live quick sales');
select is(current_setting('test.own')::jsonb #>> '{quick_sales,discount_minor}', '2000', 'owner: the discount given');
select is(current_setting('test.own')::jsonb #>> '{debt_payments,cash_minor}', '10000', 'owner: cash debt payments of this month only');
select is(current_setting('test.own')::jsonb #>> '{debt_payments,mpesa_minor}', '30000', 'owner: M-Pesa debt payments');
select is(current_setting('test.own')::jsonb #>> '{money_in,cash_minor}', '26000', 'owner: cash in from all sources');
select is(current_setting('test.own')::jsonb #>> '{money_in,mpesa_minor}', '53000', 'owner: M-Pesa in from all sources');
select is(current_setting('test.own')::jsonb #>> '{money_in,total_minor}', '79000', 'owner: total money in');
select is(current_setting('test.own')::jsonb #>> '{credit,sold_minor}', '110000', 'owner: credit sold leaves out the cancelled sale and last month');
select is(current_setting('test.own')::jsonb #>> '{credit,sold_count}', '2', 'owner: two credit sales this month');
select is(current_setting('test.own')::jsonb #>> '{credit,written_off_minor}', '60000', 'owner: the written off amount');
select is(current_setting('test.own')::jsonb #>> '{credit,owed_minor}', '105000', 'owner: what customers owe now, never another shop');
select is(current_setting('test.own')::jsonb #>> '{credit,owed_count}', '2', 'owner: two open debts');
select is(current_setting('test.own')::jsonb #>> '{credit,overdue_minor}', '65000', 'owner: the overdue part');
select is(current_setting('test.own')::jsonb #>> '{expenses,total_minor}', '55000', 'owner: expenses include staff pay and leave out the cancelled one');
select is(current_setting('test.own')::jsonb #>> '{expenses,cash_minor}', '35000', 'owner: cash expenses');
select is(current_setting('test.own')::jsonb #>> '{expenses,mpesa_minor}', '20000', 'owner: M-Pesa expenses');
select is(jsonb_array_length(current_setting('test.own')::jsonb #> '{expenses,by_category}'), 3, 'owner: three expense categories');
select is(current_setting('test.own')::jsonb #>> '{net_minor}', '24000', 'owner: money in minus expenses');
select is(current_setting('test.own')::jsonb #>> '{includes_staff_pay}', 'true', 'owner: staff pay is included');
select is(current_setting('test.own')::jsonb #>> '{top_items,0,product_name}', 'Dress', 'owner: the best seller is the dress');
select is(current_setting('test.own')::jsonb #>> '{top_items,0,quantity}', '6', 'owner: dress count adds orders, live quick sales and live credit sales');
select is(current_setting('test.own')::jsonb #>> '{top_items,1,product_name}', 'Sandals', 'owner: sandals are second');
select is(current_setting('test.own')::jsonb #>> '{top_items,1,quantity}', '4', 'owner: sandals count');
select is(jsonb_array_length(current_setting('test.own')::jsonb #> '{top_items}'), 2, 'owner: two items in the list');

/* The manager */
select is(current_setting('test.mgr')::jsonb #>> '{expenses,total_minor}', '35000', 'manager: expenses leave out staff pay');
select is(current_setting('test.mgr')::jsonb #>> '{expenses,cash_minor}', '35000', 'manager: cash expenses');
select is(current_setting('test.mgr')::jsonb #>> '{expenses,mpesa_minor}', '0', 'manager: the staff pay M-Pesa is hidden');
select is(jsonb_array_length(current_setting('test.mgr')::jsonb #> '{expenses,by_category}'), 2, 'manager: two expense categories');
select is(current_setting('test.mgr')::jsonb #>> '{includes_staff_pay}', 'false', 'manager: the answer says staff pay is not included');
select is(current_setting('test.mgr')::jsonb #>> '{net_minor}', '44000', 'manager: net uses the visible expenses');
select is((select count(*)::int from jsonb_array_elements(current_setting('test.mgr')::jsonb #> '{expenses,by_category}') e where e ->> 'category' = 'staff_pay'), 0, 'manager: no staff pay category');

/* Last month */
select is(current_setting('test.prev')::jsonb #>> '{orders,mpesa_minor}', '7000', 'last month: M-Pesa orders');
select is(current_setting('test.prev')::jsonb #>> '{debt_payments,cash_minor}', '5000', 'last month: cash debt payments');
select is(current_setting('test.prev')::jsonb #>> '{expenses,total_minor}', '12000', 'last month: rent');
select is(current_setting('test.prev')::jsonb #>> '{credit,sold_minor}', '100000', 'last month: credit sold');
select is(current_setting('test.prev')::jsonb #>> '{money_in,total_minor}', '12000', 'last month: money in');
select is(current_setting('test.prev')::jsonb #>> '{net_minor}', '0', 'last month: net');
select is(current_setting('test.prev')::jsonb #>> '{top_items,0,quantity}', '13', 'last month: dress count');

/* Another shop */
select is(current_setting('test.beta')::jsonb #>> '{orders,mpesa_minor}', '99000', 'beta: its own M-Pesa orders only');
select is(current_setting('test.beta')::jsonb #>> '{credit,owed_minor}', '777000', 'beta: its own debt only');

select * from finish();

rollback;
