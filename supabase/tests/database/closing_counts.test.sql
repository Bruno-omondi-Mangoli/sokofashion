/*
  Chunk 37: tests that try to break closing counts.
  Shops: alpha (1111 owner, 2222 manager, 3333 attendant), beta (4444 owner).
  Alpha products: P1 Dress 150000 (V1 stock 10, V2 stock 5), P2 Sandals 50000 (V3 stock 4), P3 Bag (no stock).
  Alpha cash today: one cash order of 30000 and a cash expense of 5000, no cash up, so expected cash is 25000
  and the float is unknown. Beta has a cash up two days ago with a float of 40000 and a cash expense of 3000
  yesterday, so its expected cash is 37000.
  Counts: c1 attendant (cash 24000, P1 14, P2 4), c2 attendant (cash 24500, P1 15 only),
  m1 manager (cash 25000, nothing), then a fourth attendant count is refused.
*/

begin;

select plan(58);

create schema tests;
grant usage on schema tests to authenticated;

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

create function tests.it(p uuid, q integer)
returns jsonb
language sql
as $$
  select jsonb_build_object('product_id', p, 'quantity', q)
$$;

create function tests.cnt(k text, shop uuid, cash bigint, items jsonb, note text)
returns void
language plpgsql
as $$
begin
  perform set_config('test.' || k, public.submit_closing_count(shop, cash, 0::bigint, items, note)::text, true);
exception when others then
  perform set_config('test.' || k, 'ERR ' || sqlstate, true);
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
  ('11111111-1111-4111-8111-111111111111', 'cc-owner@example.test', now()),
  ('22222222-2222-4222-8222-222222222222', 'cc-manager@example.test', now()),
  ('33333333-3333-4333-8333-333333333333', 'cc-attendant@example.test', now()),
  ('44444444-4444-4444-8444-444444444444', 'cc-beta@example.test', now());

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

insert into public.product_variants (id, shop_id, product_id, size, colour, price_minor, is_active, created_at, updated_at) values
  ('c0000001-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'M', 'Red', null, true, now(), now()),
  ('c0000001-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'L', 'Red', null, true, now(), now()),
  ('c0000001-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000002', '40', null, null, true, now(), now()),
  ('c0000001-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000003', 'One', null, null, true, now(), now()),
  ('c0000001-0000-4000-8000-000000000005', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'b0000001-0000-4000-8000-000000000004', 'One', null, null, true, now(), now());

insert into public.stock_movements (shop_id, variant_id, quantity_change, reason, created_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c0000001-0000-4000-8000-000000000001', 10, 'opening', now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c0000001-0000-4000-8000-000000000002', 5, 'opening', now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c0000001-0000-4000-8000-000000000003', 4, 'opening', now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'c0000001-0000-4000-8000-000000000005', 5, 'opening', now());

insert into public.orders (id, shop_id, reference, status, buyer_name, buyer_phone, delivery_method, delivery_note, currency_code, subtotal_minor, delivery_fee_minor, total_minor, expires_at, paid_method, paid_at) values
  ('ffffffff-ffff-4fff-8fff-fffffffffff1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-ABC234', 'paid', 'Buyer One', '254711111101', 'pickup', null, 'KES', 30000, 0, 30000, now() + interval '5 hours', 'cash', now());

insert into public.expenses (shop_id, category, amount_minor, spent_on, paid_from, note, created_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'transport', 5000, (now() at time zone 'Africa/Nairobi')::date, 'cash', null, now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'transport', 3000, (now() at time zone 'Africa/Nairobi')::date - 1, 'cash', null, now());

insert into public.cash_ups (id, shop_id, up_to_date, from_date, opening_float_minor, cash_orders_minor, cash_quick_minor, cash_expenses_minor, expected_minor, counted_minor, difference_minor, taken_out_minor, next_float_minor) values
  ('dddddddd-dddd-4ddd-8ddd-ddddddddddd1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
   (now() at time zone 'Africa/Nairobi')::date - 2, (now() at time zone 'Africa/Nairobi')::date - 2,
   40000, 0, 0, 0, 40000, 40000, 0, 0, 40000);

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
  d0 date := (now() at time zone 'Africa/Nairobi')::date;
begin
  /* The attendant: breaks the rules first, then counts twice */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.cnt('r_neg', a1, -1, '[]'::jsonb, null);
  perform tests.cnt('r_null', a1, null::bigint, '[]'::jsonb, null);
  perform tests.cnt('r_big', a1, 100000000001, '[]'::jsonb, null);
  perform tests.cnt('r_notarray', a1, 1000, '{}'::jsonb, null);
  perform tests.cnt('r_dup', a1, 1000, jsonb_build_array(tests.it(p1, 1), tests.it(p1, 2)), null);
  perform tests.cnt('r_qneg', a1, 1000, jsonb_build_array(tests.it(p1, -1)), null);
  perform tests.cnt('r_qbig', a1, 1000, jsonb_build_array(tests.it(p1, 100001)), null);
  perform tests.cnt('r_cross', a1, 1000, jsonb_build_array(tests.it(p4, 1)), null);
  perform tests.cnt('r_baduuid', a1, 1000, jsonb_build_array(jsonb_build_object('product_id', 'nope', 'quantity', 1)), null);
  perform tests.cnt('r_note', a1, 1000, '[]'::jsonb, repeat('x', 201));
  perform tests.cnt('c1', a1, 24000, jsonb_build_array(tests.it(p1, 14), tests.it(p2, 4)), null);
  perform tests.cnt('c2', a1, 24500, jsonb_build_array(tests.it(p1, 15)), 'Second count');

  /* The manager: may count, may not read anything */
  perform tests.act('22222222-2222-4222-8222-222222222222');
  perform tests.cnt('m1', a1, 25000, '[]'::jsonb, null);
  perform tests.run('rep_mgr', format($$select public.get_closing_count_report(%L::uuid, %L::date)$$, a1, d0));
  perform tests.grab('n_mgr', 'select count(*)::text from public.closing_counts');

  /* The attendant again: the fourth count today is refused, nothing can be read */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.cnt('c_limit', a1, 1000, '[]'::jsonb, null);
  perform tests.run('rep_att', format($$select public.get_closing_count_report(%L::uuid, %L::date)$$, a1, d0));
  perform tests.grab('list_att', format($$select jsonb_array_length(public.list_countable_products(%L::uuid))::text$$, a1));
  perform tests.grab('n_att', 'select count(*)::text from public.closing_counts');
  perform tests.grab('n_att_items', 'select count(*)::text from public.closing_count_items');

  /* The owner of beta: an outsider to alpha, and a carried over float for beta */
  perform tests.act('44444444-4444-4444-8444-444444444444');
  perform tests.cnt('c_out', a1, 1000, '[]'::jsonb, null);
  perform tests.run('rep_out', format($$select public.get_closing_count_report(%L::uuid, %L::date)$$, a1, d0));
  perform tests.run('list_out', format($$select public.list_countable_products(%L::uuid)$$, a1));
  perform tests.grab('n_beta_reads_alpha', format($$select count(*)::text from public.closing_counts where shop_id = %L::uuid$$, a1));
  perform tests.cnt('cb', a2, 37000, '[]'::jsonb, null);
  perform tests.grab('n_beta_own', format($$select count(*)::text from public.closing_counts where shop_id = %L::uuid$$, a2));

  /* No session */
  perform tests.act('');
  perform tests.cnt('c_none', a1, 1000, '[]'::jsonb, null);

  /* The owner of alpha: an unknown shop */
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.cnt('c_unknown', a9, 1000, '[]'::jsonb, null);
end;
$body$;

reset role;

/* Make the first count two hours old, because every row made in one test shares one clock */
update public.closing_counts set created_at = now() - interval '2 hours' where id = current_setting('test.c1')::uuid;

set local role authenticated;

do $body$
declare
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  d0 date := (now() at time zone 'Africa/Nairobi')::date;
begin
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.grab('rep', format($$select public.get_closing_count_report(%L::uuid, %L::date)::text$$, a1, d0));
  perform tests.grab('n_owner', 'select count(*)::text from public.closing_counts where shop_id = ''aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1''');
end;
$body$;

reset role;

do $body$
begin
  perform set_config('test.c1_row', (select c.counted_cash_minor || '/' || c.expected_cash_minor || '/' || c.cash_difference_minor || '/' || c.float_known::text from public.closing_counts c where c.id = current_setting('test.c1')::uuid), true);
  perform set_config('test.c1_p1', (select i.counted_qty || '/' || i.expected_qty || '/' || i.unit_price_minor from public.closing_count_items i where i.closing_count_id = current_setting('test.c1')::uuid and i.product_id = 'b0000001-0000-4000-8000-000000000001'), true);
  perform set_config('test.c1_p2', (select i.counted_qty || '/' || i.expected_qty from public.closing_count_items i where i.closing_count_id = current_setting('test.c1')::uuid and i.product_id = 'b0000001-0000-4000-8000-000000000002'), true);
  perform set_config('test.n_c1_items', (select count(*)::text from public.closing_count_items i where i.closing_count_id = current_setting('test.c1')::uuid), true);
  perform set_config('test.c2_p2', (select coalesce(i.counted_qty::text, 'null') || '/' || i.expected_qty from public.closing_count_items i where i.closing_count_id = current_setting('test.c2')::uuid and i.product_id = 'b0000001-0000-4000-8000-000000000002'), true);
  perform set_config('test.n_c2_items', (select count(*)::text from public.closing_count_items i where i.closing_count_id = current_setting('test.c2')::uuid), true);
  perform set_config('test.m1_null', (select (count(*) filter (where i.counted_qty is null))::text || '/' || count(*)::text from public.closing_count_items i where i.closing_count_id = current_setting('test.m1')::uuid), true);
  perform set_config('test.n_p3', (select count(*)::text from public.closing_count_items i where i.product_id = 'b0000001-0000-4000-8000-000000000003'), true);
  perform set_config('test.n_moves', (select count(*)::text from public.stock_movements where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), true);
  perform set_config('test.cb_row', (select c.counted_cash_minor || '/' || c.expected_cash_minor || '/' || c.cash_difference_minor || '/' || c.float_known::text from public.closing_counts c where c.id = current_setting('test.cb')::uuid), true);
end;
$body$;

/* Fixture proof */
select is((select count(*)::int from public.products where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 3, 'fixture: alpha has three products');
select is((select count(*)::int from public.stock_movements where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 3, 'fixture: alpha has three stock rows');

/* Permissions */
select is(has_function_privilege('anon', 'public.submit_closing_count(uuid, bigint, bigint, jsonb, text)', 'execute'), false, 'anon cannot submit a closing count');
select is(has_function_privilege('anon', 'public.get_closing_count_report(uuid, date)', 'execute'), false, 'anon cannot read the closing count report');
select is(has_function_privilege('anon', 'public.list_countable_products(uuid)', 'execute'), false, 'anon cannot list countable products');
select is(has_function_privilege('authenticated', 'public.submit_closing_count(uuid, bigint, bigint, jsonb, text)', 'execute'), true, 'authenticated can run submit_closing_count');
select is(has_function_privilege('authenticated', 'public.get_closing_count_report(uuid, date)', 'execute'), true, 'authenticated can run get_closing_count_report');
select is(has_function_privilege('authenticated', 'public.list_countable_products(uuid)', 'execute'), true, 'authenticated can run list_countable_products');
select is(has_table_privilege('anon', 'public.closing_counts', 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE'), false, 'anon has no permission on closing counts');
select is(has_table_privilege('anon', 'public.closing_count_items', 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE'), false, 'anon has no permission on closing count items');
select is(has_table_privilege('authenticated', 'public.closing_counts', 'INSERT,UPDATE,DELETE,TRUNCATE'), false, 'authenticated cannot write closing counts directly');
select is(has_table_privilege('authenticated', 'public.closing_count_items', 'INSERT,UPDATE,DELETE,TRUNCATE'), false, 'authenticated cannot write closing count items directly');
select is((select relrowsecurity from pg_class where oid = 'public.closing_counts'::regclass), true, 'row security is on for closing counts');
select is((select relrowsecurity from pg_class where oid = 'public.closing_count_items'::regclass), true, 'row security is on for closing count items');

/* Breaking the input rules */
select is(current_setting('test.r_neg'), 'ERR 22023', 'a negative cash amount is refused');
select is(current_setting('test.r_null'), 'ERR 22023', 'a missing cash amount is refused');
select is(current_setting('test.r_big'), 'ERR 22023', 'a cash amount above the maximum is refused');
select is(current_setting('test.r_notarray'), 'ERR 22023', 'a stock list that is not a list is refused');
select is(current_setting('test.r_dup'), 'ERR 22023', 'the same product twice is refused');
select is(current_setting('test.r_qneg'), 'ERR 22023', 'a negative quantity is refused');
select is(current_setting('test.r_qbig'), 'ERR 22023', 'a quantity above 100000 is refused');
select is(current_setting('test.r_cross'), 'ERR SF002', 'a product of another shop cannot be counted');
select is(current_setting('test.r_baduuid'), 'ERR 22023', 'a product id that is not a uuid is refused');
select is(current_setting('test.r_note'), 'ERR 22023', 'a note above 200 characters is refused');

/* Counting and the daily limit */
select isnt(left(current_setting('test.c1'), 3), 'ERR', 'an attendant can save a closing count');
select isnt(left(current_setting('test.c2'), 3), 'ERR', 'an attendant can count again');
select isnt(left(current_setting('test.m1'), 3), 'ERR', 'a manager can save a closing count');
select is(current_setting('test.c_limit'), 'ERR SF021', 'a fourth count in one day is refused');

/* Outsiders */
select is(current_setting('test.c_out'), 'ERR 42501', 'the owner of another shop cannot save a count');
select is(current_setting('test.rep_out'), '42501', 'the owner of another shop cannot read the report');
select is(current_setting('test.list_out'), '42501', 'the owner of another shop cannot list the products');
select is(current_setting('test.c_none'), 'ERR 42501', 'a caller with no session cannot save a count');
select is(current_setting('test.c_unknown'), 'ERR 42501', 'an unknown shop gives the same refusal');

/* Only the owner reads */
select is(current_setting('test.rep_mgr'), '42501', 'a manager cannot read the report');
select is(current_setting('test.rep_att'), '42501', 'an attendant cannot read the report');
select is(current_setting('test.list_att'), '3', 'an attendant can list the products to count');
select is(current_setting('test.n_att'), '0', 'an attendant reads no closing counts');
select is(current_setting('test.n_att_items'), '0', 'an attendant reads no count items');
select is(current_setting('test.n_mgr'), '0', 'a manager reads no closing counts');
select is(current_setting('test.n_owner'), '3', 'the owner reads the three counts');
select is(current_setting('test.n_beta_reads_alpha'), '0', 'the owner of another shop reads none of them');
select is(current_setting('test.n_beta_own'), '1', 'the owner of beta reads their own count');

/* What was stored */
select is(current_setting('test.c1_row'), '24000/25000/-1000/false', 'the database froze the expected cash and worked out the difference');
select is(current_setting('test.c1_p1'), '14/15/150000', 'the dress count adds the stock of both variants');
select is(current_setting('test.c1_p2'), '4/4', 'the sandals match the system');
select is(current_setting('test.n_c1_items'), '2', 'a product with no stock and no count is left out');
select is(current_setting('test.c2_p2'), 'null/4', 'a product with stock that was not typed is stored as not counted');
select is(current_setting('test.n_c2_items'), '2', 'the second count holds the typed product and the not counted one');
select is(current_setting('test.m1_null'), '2/2', 'a cash only count stores every product with stock as not counted');
select is(current_setting('test.n_p3'), '0', 'the bag with no stock never appears');
select is(current_setting('test.n_moves'), '3', 'counting wrote no stock rows');
select is(current_setting('test.cb_row'), '37000/37000/0/true', 'the expected cash starts from the last float');

/* The owner report */
select is(jsonb_array_length(current_setting('test.rep')::jsonb), 3, 'the report holds the three counts');
select is((select e ->> 'cash_after_minor' from jsonb_array_elements(current_setting('test.rep')::jsonb) e where e ->> 'counted_cash_minor' = '24000'), '25000', 'cash written after the first count is shown');
select is((select e ->> 'cash_after_minor' from jsonb_array_elements(current_setting('test.rep')::jsonb) e where e ->> 'counted_cash_minor' = '24500'), '0', 'nothing was written after the second count');
select is((select e ->> 'counted_by_role' from jsonb_array_elements(current_setting('test.rep')::jsonb) e where e ->> 'counted_cash_minor' = '24000'), 'attendant', 'the report names the attendant role');
select is((select e ->> 'counted_by_role' from jsonb_array_elements(current_setting('test.rep')::jsonb) e where e ->> 'counted_cash_minor' = '25000'), 'manager', 'the report names the manager role');
select is((select jsonb_array_length(e -> 'items') from jsonb_array_elements(current_setting('test.rep')::jsonb) e where e ->> 'counted_cash_minor' = '24000'), 2, 'the report holds the items of a count');

select * from finish();

rollback;
