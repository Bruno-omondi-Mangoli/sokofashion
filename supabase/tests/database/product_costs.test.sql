/*
  Chunk 41: tests that try to break product costs and the estimated profit (D106).
  Shops: alpha (1111 owner, 2222 manager, 3333 attendant), beta (4444 owner).
  Alpha products: P1 Dress, P2 Sandals, P3 Bag (never gets a cost). Beta product P4.
  Costs set by the owner: Dress 100000 from 40 days before this month, then 120000 from today. Sandals 30000.
  This month: O1 cash 300000 (Dress x2), O2 M-Pesa 100000 (Sandals x2), quick sale Q1 cash 50000 (Sandals x1),
  Q2 cancelled (Dress x5), credit C1 150000 (Dress x1), C2 40000 (Bag x2), C3 60000 written off, expense 5000.
  Sales earned 400000 + 50000 + 250000 - 60000 = 640000. Cost of goods 240000 + 60000 + 30000 + 120000 = 450000.
  Profit 640000 - 450000 - 5000 = 185000. The Bag has no cost, so 2 units are missing.
  Last month: O3 M-Pesa 500000 (Dress x3) with the old cost 100000, expense 12000, so profit 188000.
  Beta: one M-Pesa order of 99000 for its bag, with no cost.
*/

begin;

select plan(46);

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

insert into auth.users (id, email, email_confirmed_at) values
  ('11111111-1111-4111-8111-111111111111', 'pc-owner@example.test', now()),
  ('22222222-2222-4222-8222-222222222222', 'pc-manager@example.test', now()),
  ('33333333-3333-4333-8333-333333333333', 'pc-attendant@example.test', now()),
  ('44444444-4444-4444-8444-444444444444', 'pc-beta@example.test', now());

set local session_replication_role = replica;

insert into public.shops (id, slug, name, country_code, currency_code, language, status, created_at, updated_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'alphashop', 'Alpha Shop', 'KE', 'KES', 'en', 'active', now(), now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'betashop', 'Beta Shop', 'KE', 'KES', 'en', 'active', now(), now());

insert into public.shop_members (id, shop_id, user_id, role, is_active, created_at) values
  ('99999999-9999-4999-8999-999999999991', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '11111111-1111-4111-8111-111111111111', 'owner', true, now()),
  ('99999999-9999-4999-8999-999999999992', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '22222222-2222-4222-8222-222222222222', 'manager', true, now()),
  ('99999999-9999-4999-8999-999999999993', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '33333333-3333-4333-8333-333333333333', 'attendant', true, now()),
  ('99999999-9999-4999-8999-999999999994', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', '44444444-4444-4444-8444-444444444444', 'owner', true, now());

insert into public.products (id, shop_id, category_code, name, price_minor, currency_code, status, created_at, updated_at) values
  ('b0000001-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'clothes', 'Dress', 150000, 'KES', 'active', now(), now()),
  ('b0000001-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'shoes', 'Sandals', 50000, 'KES', 'active', now(), now()),
  ('b0000001-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'bags', 'Bag', 20000, 'KES', 'draft', now(), now()),
  ('b0000001-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'bags', 'Beta bag', 10000, 'KES', 'active', now(), now());

insert into public.orders (id, shop_id, reference, status, buyer_name, buyer_phone, delivery_method, delivery_note, currency_code, subtotal_minor, delivery_fee_minor, total_minor, expires_at, paid_method, paid_at) values
  ('f0000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFPC2345', 'paid', 'Buyer One', '254711111101', 'pickup', null, 'KES', 300000, 0, 300000, now() + interval '5 hours', 'cash', now()),
  ('f0000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFPC3456', 'paid', 'Buyer Two', '254711111102', 'pickup', null, 'KES', 100000, 0, 100000, now() + interval '5 hours', 'mpesa', now()),
  ('f0000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFPC4567', 'paid', 'Buyer Three', '254711111103', 'pickup', null, 'KES', 500000, 0, 500000, now() + interval '5 hours', 'mpesa', ((tests.m0() - 5)::timestamp + interval '12 hours') at time zone 'Africa/Nairobi'),
  ('f0000000-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'SFPC5678', 'paid', 'Buyer Four', '254711111104', 'pickup', null, 'KES', 99000, 0, 99000, now() + interval '5 hours', 'mpesa', now());

insert into public.order_items (order_id, shop_id, product_id, variant_id, product_name, variant_label, quantity, unit_price_minor) values
  ('f0000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 2, 150000),
  ('f0000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000002', 'c0000001-0000-4000-8000-000000000002', 'Sandals', '40', 2, 50000),
  ('f0000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 3, 150000),
  ('f0000000-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'b0000001-0000-4000-8000-000000000004', 'c0000001-0000-4000-8000-000000000005', 'Beta bag', 'One', 1, 99000);

insert into public.quick_sales (id, shop_id, sale_date, method, list_total_minor, received_minor, note, voided_at, void_reason) values
  ('a1000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', tests.d0(), 'cash', 50000, 50000, null, null, null),
  ('a1000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', tests.d0(), 'cash', 750000, 750000, null, now(), 'Wrong sale');

insert into public.quick_sale_items (quick_sale_id, shop_id, product_id, variant_id, product_name, variant_label, quantity, unit_price_minor, stock_movement_id) values
  ('a1000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000002', 'c0000001-0000-4000-8000-000000000002', 'Sandals', '40', 1, 50000, 'e0000000-0000-4000-8000-000000000001'),
  ('a1000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 5, 150000, 'e0000000-0000-4000-8000-000000000002');

insert into public.credit_sales (id, shop_id, customer_name, customer_phone, sale_date, due_date, list_total_minor, voided_at, void_reason, written_off_at, write_off_reason) values
  ('c5000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Mama Wanjiku', '254712345678', tests.d0(), tests.d0() + 14, 150000, null, null, null, null),
  ('c5000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Baba Otieno', '254722000111', tests.d0(), tests.d0() + 14, 40000, null, null, null, null),
  ('c5000000-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Zawadi', '254744000333', tests.d0(), tests.d0() + 7, 60000, null, null, now(), 'Cannot pay');

insert into public.credit_sale_items (credit_sale_id, shop_id, product_id, variant_id, product_name, variant_label, quantity, unit_price_minor, stock_movement_id) values
  ('c5000000-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'c0000001-0000-4000-8000-000000000001', 'Dress', 'M', 1, 150000, 'e0000000-0000-4000-8000-000000000003'),
  ('c5000000-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000003', 'c0000001-0000-4000-8000-000000000004', 'Bag', 'One', 2, 20000, 'e0000000-0000-4000-8000-000000000004');

insert into public.expenses (shop_id, category, amount_minor, spent_on, paid_from, note, created_at, voided_at, void_reason) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'transport', 5000, tests.d0(), 'cash', null, now(), null, null),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'rent', 12000, tests.m0() - 5, 'cash', null, now(), null, null);

set local session_replication_role = origin;

set local role authenticated;

do $body$
declare
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  a2 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2';
  a9 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa9';
  p1 constant uuid := 'b0000001-0000-4000-8000-000000000001';
  p2 constant uuid := 'b0000001-0000-4000-8000-000000000002';
  p4 constant uuid := 'b0000001-0000-4000-8000-000000000004';
  unk constant uuid := 'b0000001-0000-4000-8000-0000000000ff';
  d0 date := tests.d0();
  m0 date := tests.m0();
  pm date := (tests.m0() - interval '1 month')::date;
begin
  /* The attendant */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.run('set_att', format($$select public.set_product_cost(%L::uuid, %L::uuid, 1000, %L::date)$$, a1, p1, d0));
  perform tests.run('list_att', format($$select public.list_product_costs(%L::uuid)$$, a1));

  /* The manager */
  perform tests.act('22222222-2222-4222-8222-222222222222');
  perform tests.run('set_mgr', format($$select public.set_product_cost(%L::uuid, %L::uuid, 1000, %L::date)$$, a1, p1, d0));
  perform tests.run('list_mgr', format($$select public.list_product_costs(%L::uuid)$$, a1));
  perform tests.grab('mgr', format($$select public.get_month_report(%L::uuid, %L::date)::text$$, a1, m0));

  /* The owner of beta, an outsider to alpha */
  perform tests.act('44444444-4444-4444-8444-444444444444');
  perform tests.run('set_out', format($$select public.set_product_cost(%L::uuid, %L::uuid, 1000, %L::date)$$, a1, p1, d0));
  perform tests.run('list_out', format($$select public.list_product_costs(%L::uuid)$$, a1));
  perform tests.grab('beta', format($$select public.get_month_report(%L::uuid, %L::date)::text$$, a2, m0));

  /* The owner of alpha: first the bad requests */
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.run('set_unkshop', format($$select public.set_product_cost(%L::uuid, %L::uuid, 1000, %L::date)$$, a9, p1, d0));
  perform tests.run('set_neg', format($$select public.set_product_cost(%L::uuid, %L::uuid, -1, %L::date)$$, a1, p1, d0));
  perform tests.run('set_big', format($$select public.set_product_cost(%L::uuid, %L::uuid, 100000001, %L::date)$$, a1, p1, d0));
  perform tests.run('set_null', format($$select public.set_product_cost(%L::uuid, %L::uuid, null::bigint, %L::date)$$, a1, p1, d0));
  perform tests.run('set_future', format($$select public.set_product_cost(%L::uuid, %L::uuid, 1000, %L::date)$$, a1, p1, d0 + 1));
  perform tests.run('set_old', format($$select public.set_product_cost(%L::uuid, %L::uuid, 1000, %L::date)$$, a1, p1, d0 - 401));
  perform tests.run('set_nodate', format($$select public.set_product_cost(%L::uuid, %L::uuid, 1000, null::date)$$, a1, p1));
  perform tests.run('set_cross', format($$select public.set_product_cost(%L::uuid, %L::uuid, 1000, %L::date)$$, a1, p4, d0));
  perform tests.run('set_unknown', format($$select public.set_product_cost(%L::uuid, %L::uuid, 1000, %L::date)$$, a1, unk, d0));

  /* Then the good ones */
  perform tests.run('set_p1a', format($$select public.set_product_cost(%L::uuid, %L::uuid, 100000, %L::date)$$, a1, p1, m0 - 40));
  perform tests.run('set_p1b', format($$select public.set_product_cost(%L::uuid, %L::uuid, 120000, %L::date)$$, a1, p1, d0));
  perform tests.run('set_p2', format($$select public.set_product_cost(%L::uuid, %L::uuid, 30000, %L::date)$$, a1, p2, m0 - 40));

  perform tests.grab('list', format($$select public.list_product_costs(%L::uuid)::text$$, a1));
  perform tests.grab('own', format($$select public.get_month_report(%L::uuid, %L::date)::text$$, a1, m0));
  perform tests.grab('prev', format($$select public.get_month_report(%L::uuid, %L::date)::text$$, a1, pm));

  /* Nobody reads or writes the table directly, not even the owner */
  perform tests.run('t_read', 'select count(*) from public.product_costs');
  perform tests.run('t_write', format($$insert into public.product_costs (shop_id, product_id, cost_minor, effective_from) values (%L::uuid, %L::uuid, 1, %L::date)$$, a1, p1, d0));
end;
$body$;

reset role;

/* Fixture proof */
select is((select count(*)::int from public.products where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 3, 'fixture: alpha has three products');
select is((select count(*)::int from public.orders where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1' and status = 'paid'), 3, 'fixture: alpha has three paid orders');

/* Structure and permissions */
select is((select count(*)::int from unnest(array['public.set_product_cost(uuid, uuid, bigint, date)', 'public.list_product_costs(uuid)']) as f(sig) where has_function_privilege('anon', f.sig, 'execute')), 0, 'anon cannot run the cost functions');
select is((select count(*)::int from unnest(array['public.set_product_cost(uuid, uuid, bigint, date)', 'public.list_product_costs(uuid)']) as f(sig) where has_function_privilege('authenticated', f.sig, 'execute')), 2, 'signed in users can run the two cost functions');
select is((select count(*)::int from unnest(array['anon', 'authenticated']) as r(rname) where has_table_privilege(r.rname::name, 'public.product_costs', 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')), 0, 'anon and signed in users have no permission on the cost table');
select is((select relrowsecurity from pg_class where oid = 'public.product_costs'::regclass), true, 'row security is on for the cost table');
select is((select count(*)::int from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('set_product_cost', 'list_product_costs') and p.prosecdef and p.proconfig::text like '%search_path%'), 2, 'both cost functions are security definer with a fixed search_path');

/* Refusals when setting a cost */
select is(current_setting('test.set_att'), '42501', 'an attendant cannot set a cost');
select is(current_setting('test.set_mgr'), '42501', 'a manager cannot set a cost');
select is(current_setting('test.set_out'), '42501', 'the owner of another shop cannot set a cost');
select is(current_setting('test.set_unkshop'), '42501', 'an unknown shop gives the same refusal');
select is(current_setting('test.set_neg'), '22023', 'a negative cost is refused');
select is(current_setting('test.set_big'), '22023', 'a cost above the maximum is refused');
select is(current_setting('test.set_null'), '22023', 'a missing cost is refused');
select is(current_setting('test.set_future'), '22023', 'a start date in the future is refused');
select is(current_setting('test.set_old'), '22023', 'a start date more than 400 days back is refused');
select is(current_setting('test.set_nodate'), '22023', 'a missing start date is refused');
select is(current_setting('test.set_cross'), 'SF002', 'a product of another shop cannot be given a cost');
select is(current_setting('test.set_unknown'), 'SF002', 'an unknown product gives the same refusal');

/* Refusals when reading costs */
select is(current_setting('test.list_att'), '42501', 'an attendant cannot list costs');
select is(current_setting('test.list_mgr'), '42501', 'a manager cannot list costs');
select is(current_setting('test.list_out'), '42501', 'the owner of another shop cannot list costs');

/* The table is closed to everybody */
select is(current_setting('test.t_read'), '42501', 'the owner cannot read the cost table directly');
select is(current_setting('test.t_write'), '42501', 'the owner cannot write the cost table directly');

/* Setting costs */
select is(current_setting('test.set_p1a'), 'ok', 'the owner can set the first dress cost');
select is(current_setting('test.set_p1b'), 'ok', 'the owner can set a new dress cost from today');
select is(current_setting('test.set_p2'), 'ok', 'the owner can set the sandals cost');
select is((select count(*)::int from public.product_costs where product_id = 'b0000001-0000-4000-8000-000000000001'), 2, 'the old dress cost is kept as history');
select is((select count(*)::int from public.product_costs where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1' and created_by = '11111111-1111-4111-8111-111111111111'), 3, 'every cost row stores who set it');

/* The owner list */
select is(jsonb_array_length(current_setting('test.list')::jsonb), 3, 'the list holds the three products of the shop');
select is((select e ->> 'cost_minor' from jsonb_array_elements(current_setting('test.list')::jsonb) e where e ->> 'name' = 'Dress'), '120000', 'the list shows the newest dress cost');
select is((select e ->> 'cost_minor' from jsonb_array_elements(current_setting('test.list')::jsonb) e where e ->> 'name' = 'Sandals'), '30000', 'the list shows the sandals cost');
select is((select jsonb_typeof(e -> 'cost_minor') from jsonb_array_elements(current_setting('test.list')::jsonb) e where e ->> 'name' = 'Bag'), 'null', 'a product with no cost shows null');
select is((select count(*)::int from jsonb_array_elements(current_setting('test.list')::jsonb) e where e ->> 'name' = 'Beta bag'), 0, 'the list never holds a product of another shop');

/* The owner report, this month */
select is(current_setting('test.own')::jsonb #>> '{profit,sales_earned_minor}', '640000', 'sales earned adds orders, quick sales and credit sales and takes off write offs');
select is(current_setting('test.own')::jsonb #>> '{profit,cogs_minor}', '450000', 'cost of goods uses the cost of the day and leaves out the cancelled sale');
select is(current_setting('test.own')::jsonb #>> '{profit,missing_cost_units}', '2', 'two units have no cost');
select is(current_setting('test.own')::jsonb #>> '{profit,profit_minor}', '185000', 'the estimated profit is sales minus costs minus expenses');
select is(current_setting('test.own')::jsonb #>> '{profit,missing_cost_items,0}', 'Bag', 'the item with no cost is named');
select is(jsonb_typeof(current_setting('test.mgr')::jsonb #> '{profit}'), 'null', 'a manager gets no profit');

/* Last month keeps the old cost */
select is(current_setting('test.prev')::jsonb #>> '{profit,cogs_minor}', '300000', 'last month uses the cost that was in effect then');
select is(current_setting('test.prev')::jsonb #>> '{profit,profit_minor}', '188000', 'last month profit');
select is(current_setting('test.prev')::jsonb #>> '{profit,missing_cost_units}', '0', 'last month has no missing costs');
select is(current_setting('test.prev')::jsonb #>> '{profit,sales_earned_minor}', '500000', 'last month sales earned');

/* Another shop */
select is(current_setting('test.beta')::jsonb #>> '{profit,cogs_minor}', '0', 'beta cost of goods never uses alpha costs');
select is(current_setting('test.beta')::jsonb #>> '{profit,missing_cost_units}', '1', 'beta has its own missing cost');

select * from finish();

rollback;
