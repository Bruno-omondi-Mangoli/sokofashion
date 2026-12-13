/*
  Chunk 39: tests that try to break credit sales and debts (D103, D104).
  Shops: alpha (1111 owner, 2222 manager, 3333 attendant), beta (4444 owner).
  Alpha: one dress (150000, variant V1, stock 10). Beta: one bag variant V5.
  Story: attendant tries a credit sale before the owner sets a limit (refused), the owner sets 400000.
  s1 Mama Wanjiku 150000 with 50000 cash paid now, s2 same customer 300000, s4 Baba Otieno 150000.
  s1: M-Pesa 30000 (reversed by the owner), then cash 100000 closes it. s2: M-Pesa 20000, then written off.
  s4 is cancelled. s5 Wanjiru 150000. Closing count c1 (cash 150000, M-Pesa 20000), then the owner cash up
  of 150000 locks today, and cash on s5 is refused while M-Pesa on s5 is allowed.
*/

begin;

select plan(87);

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

create function tests.it(v uuid, q integer)
returns jsonb
language sql
as $$
  select jsonb_build_object('variant_id', v, 'quantity', q)
$$;

create function tests.cs(k text, shop uuid, items jsonb, nm text, ph text, due date, paid bigint, meth public.payment_method, note text)
returns void
language plpgsql
as $$
begin
  perform set_config('test.' || k, public.add_credit_sale(shop, items, nm, ph, due, paid, meth, note)::text, true);
exception when others then
  perform set_config('test.' || k, 'ERR ' || sqlstate, true);
end;
$$;

create function tests.pay(k text, sale uuid, meth public.payment_method, amt bigint)
returns void
language plpgsql
as $$
begin
  perform set_config('test.' || k, public.add_debt_payment(sale, meth, amt)::text, true);
exception when others then
  perform set_config('test.' || k, 'ERR ' || sqlstate, true);
end;
$$;

create function tests.cnt(k text, shop uuid, cash bigint, mpesa bigint, items jsonb, note text)
returns void
language plpgsql
as $$
begin
  perform set_config('test.' || k, public.submit_closing_count(shop, cash, mpesa, items, note)::text, true);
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
  ('11111111-1111-4111-8111-111111111111', 'cr-owner@example.test', now()),
  ('22222222-2222-4222-8222-222222222222', 'cr-manager@example.test', now()),
  ('33333333-3333-4333-8333-333333333333', 'cr-attendant@example.test', now()),
  ('44444444-4444-4444-8444-444444444444', 'cr-beta@example.test', now());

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
  ('b0000001-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'bags', 'Beta bag', 10000, 'KES', 'active', now(), now());

insert into public.product_variants (id, shop_id, product_id, size, colour, price_minor, is_active, created_at, updated_at) values
  ('c0000001-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'M', 'Red', null, true, now(), now()),
  ('c0000001-0000-4000-8000-000000000005', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'b0000001-0000-4000-8000-000000000004', 'One', null, null, true, now(), now());

insert into public.stock_movements (shop_id, variant_id, quantity_change, reason, created_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c0000001-0000-4000-8000-000000000001', 10, 'opening', now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'c0000001-0000-4000-8000-000000000005', 5, 'opening', now());

set local session_replication_role = origin;

set local role authenticated;

do $body$
declare
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  v1 constant uuid := 'c0000001-0000-4000-8000-000000000001';
  v5 constant uuid := 'c0000001-0000-4000-8000-000000000005';
  d0 date := (now() at time zone 'Africa/Nairobi')::date;
  nom public.payment_method := null;
begin
  /* The attendant tries a credit sale before the owner has set any limit */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.cs('s0', a1, jsonb_build_array(tests.it(v1, 1)), 'Nobody Yet', '0700111222', d0 + 14, 0, nom, null);

  /* Who may set the limit */
  perform tests.run('lim_att', format($$select public.set_shop_credit_limit(%L::uuid, 400000)$$, a1));
  perform tests.act('22222222-2222-4222-8222-222222222222');
  perform tests.run('lim_mgr', format($$select public.set_shop_credit_limit(%L::uuid, 400000)$$, a1));
  perform tests.act('44444444-4444-4444-8444-444444444444');
  perform tests.run('lim_out', format($$select public.set_shop_credit_limit(%L::uuid, 400000)$$, a1));
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.run('lim_neg', format($$select public.set_shop_credit_limit(%L::uuid, -1)$$, a1));
  perform tests.run('lim_big', format($$select public.set_shop_credit_limit(%L::uuid, 100000000001)$$, a1));
  perform tests.run('lim_ok', format($$select public.set_shop_credit_limit(%L::uuid, 400000)$$, a1));
  perform tests.grab('lim_read', format($$select credit_limit_minor::text from public.shops where id = %L::uuid$$, a1));

  /* Nobody reads or writes the tables directly */
  perform tests.run('t_read1', 'select count(*) from public.credit_sales');
  perform tests.run('t_read2', 'select count(*) from public.credit_sale_items');
  perform tests.run('t_read3', 'select count(*) from public.debt_payments');
  perform tests.run('t_write', 'delete from public.debt_payments');

  /* The attendant breaks the input rules, then sells on credit */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.cs('r_name', a1, jsonb_build_array(tests.it(v1, 1)), 'A', '0712345678', d0 + 14, 0, nom, null);
  perform tests.cs('r_phone', a1, jsonb_build_array(tests.it(v1, 1)), 'Mama Wanjiku', '12345', d0 + 14, 0, nom, null);
  perform tests.cs('r_due_past', a1, jsonb_build_array(tests.it(v1, 1)), 'Mama Wanjiku', '0712345678', d0 - 1, 0, nom, null);
  perform tests.cs('r_due_far', a1, jsonb_build_array(tests.it(v1, 1)), 'Mama Wanjiku', '0712345678', d0 + 181, 0, nom, null);
  perform tests.cs('r_paid_all', a1, jsonb_build_array(tests.it(v1, 1)), 'Mama Wanjiku', '0712345678', d0 + 14, 150000, 'cash', null);
  perform tests.cs('r_nomethod', a1, jsonb_build_array(tests.it(v1, 1)), 'Mama Wanjiku', '0712345678', d0 + 14, 10000, nom, null);
  perform tests.cs('r_noitems', a1, '[]'::jsonb, 'Mama Wanjiku', '0712345678', d0 + 14, 0, nom, null);
  perform tests.cs('r_dup', a1, jsonb_build_array(tests.it(v1, 1), tests.it(v1, 2)), 'Mama Wanjiku', '0712345678', d0 + 14, 0, nom, null);
  perform tests.cs('r_stock', a1, jsonb_build_array(tests.it(v1, 11)), 'Mama Wanjiku', '0712345678', d0 + 14, 0, nom, null);
  perform tests.cs('r_cross', a1, jsonb_build_array(tests.it(v5, 1)), 'Mama Wanjiku', '0712345678', d0 + 14, 0, nom, null);
  perform tests.cs('r_limit', a1, jsonb_build_array(tests.it(v1, 3)), 'Mama Wanjiku', '0712345678', d0 + 14, 0, nom, null);
  perform tests.cs('s1', a1, jsonb_build_array(tests.it(v1, 1)), 'Mama Wanjiku', '0712 345 678', d0 + 14, 50000, 'cash', null);
  perform tests.cs('s2', a1, jsonb_build_array(tests.it(v1, 2)), 'Mama Wanjiku', '+254712345678', d0 + 30, 0, nom, null);
  perform tests.cs('r_limit2', a1, jsonb_build_array(tests.it(v1, 1)), 'Mama Wanjiku', '0712345678', d0 + 7, 0, nom, null);
  perform tests.cs('s4', a1, jsonb_build_array(tests.it(v1, 1)), 'Baba Otieno', '0722000111', d0 + 7, 0, nom, null);

  /* Payments */
  perform tests.pay('pm1', current_setting('test.s1')::uuid, 'mpesa', 30000);
  perform tests.pay('r_over', current_setting('test.s1')::uuid, 'cash', 70001);
  perform tests.pay('r_zero', current_setting('test.s1')::uuid, 'cash', 0);
  perform tests.pay('r_pmeth', current_setting('test.s1')::uuid, nom, 1000);
  perform tests.act('44444444-4444-4444-8444-444444444444');
  perform tests.pay('r_out', current_setting('test.s1')::uuid, 'cash', 1000);
  perform tests.pay('r_unknown', 'ffffffff-ffff-4fff-8fff-ffffffffffff'::uuid, 'cash', 1000);

  /* Who sees what */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.grab('d_att_n', format($$select jsonb_array_length(public.get_debts(%L::uuid) -> 'debts')::text$$, a1));
  perform tests.grab('d_att_phone', format($$select jsonb_typeof(public.get_debts(%L::uuid) -> 'debts' -> 0 -> 'customer_phone')$$, a1));
  perform tests.grab('d_att_pay', format($$select jsonb_array_length(e -> 'payments')::text from jsonb_array_elements(public.get_debts(%L::uuid) -> 'debts') e where e ->> 'id' = %L$$, a1, current_setting('test.s1')));
  perform tests.act('22222222-2222-4222-8222-222222222222');
  perform tests.grab('d_mgr_phone', format($$select public.get_debts(%L::uuid) -> 'debts' -> 0 ->> 'customer_phone'$$, a1));
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.grab('d_own_n', format($$select jsonb_array_length(public.get_debts(%L::uuid) -> 'debts')::text$$, a1));
  perform tests.grab('d_own_pay_n', format($$select jsonb_array_length(e -> 'payments')::text from jsonb_array_elements(public.get_debts(%L::uuid) -> 'debts') e where e ->> 'id' = %L$$, a1, current_setting('test.s1')));
  perform tests.grab('d_own_bal', format($$select e ->> 'balance_minor' from jsonb_array_elements(public.get_debts(%L::uuid) -> 'debts') e where e ->> 'id' = %L$$, a1, current_setting('test.s1')));
  perform tests.act('44444444-4444-4444-8444-444444444444');
  perform tests.run('d_out', format($$select public.get_debts(%L::uuid)$$, a1));

  /* Reversing a payment */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.run('vp_att', format($$select public.void_debt_payment(%L::uuid, 'Typed twice')$$, current_setting('test.pm1')));
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.run('vp_short', format($$select public.void_debt_payment(%L::uuid, 'x')$$, current_setting('test.pm1')));
  perform tests.run('vp_ok', format($$select public.void_debt_payment(%L::uuid, 'Typed twice')$$, current_setting('test.pm1')));
  perform tests.run('vp_again', format($$select public.void_debt_payment(%L::uuid, 'Typed twice')$$, current_setting('test.pm1')));
end;
$body$;

reset role;

/* The id of the reversal row, to try reversing a reversal */
select set_config('test.rev1', (select id::text from public.debt_payments where reverses_id = current_setting('test.pm1')::uuid), true);

set local role authenticated;

do $body$
declare
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  v1 constant uuid := 'c0000001-0000-4000-8000-000000000001';
  d0 date := (now() at time zone 'Africa/Nairobi')::date;
  nom public.payment_method := null;
begin
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.run('vp_rev', format($$select public.void_debt_payment(%L::uuid, 'Undo again')$$, current_setting('test.rev1')));

  /* The attendant closes s1 and pays part of s2 */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.pay('pcash', current_setting('test.s1')::uuid, 'cash', 100000);
  perform tests.pay('r_closed', current_setting('test.s1')::uuid, 'cash', 1);
  perform tests.pay('p2', current_setting('test.s2')::uuid, 'mpesa', 20000);

  /* Cancelling a credit sale */
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.run('vs_paid', format($$select public.void_credit_sale(%L::uuid, 'Customer changed mind')$$, current_setting('test.s2')));
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.run('vs_att', format($$select public.void_credit_sale(%L::uuid, 'Customer cancelled')$$, current_setting('test.s4')));
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.run('vs_short', format($$select public.void_credit_sale(%L::uuid, 'x')$$, current_setting('test.s4')));
  perform tests.run('vs_ok', format($$select public.void_credit_sale(%L::uuid, 'Customer cancelled')$$, current_setting('test.s4')));
  perform tests.run('vs_again', format($$select public.void_credit_sale(%L::uuid, 'Customer cancelled')$$, current_setting('test.s4')));

  /* Writing off a debt */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.run('wo_att', format($$select public.write_off_credit_sale(%L::uuid, 'Customer cannot pay')$$, current_setting('test.s2')));
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.run('wo_short', format($$select public.write_off_credit_sale(%L::uuid, 'x')$$, current_setting('test.s2')));
  perform tests.run('wo_ok', format($$select public.write_off_credit_sale(%L::uuid, 'Customer cannot pay')$$, current_setting('test.s2')));
  perform tests.run('wo_again', format($$select public.write_off_credit_sale(%L::uuid, 'Customer cannot pay')$$, current_setting('test.s2')));
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.pay('r_off', current_setting('test.s2')::uuid, 'cash', 1000);

  /* A fifth credit sale, then the closing count, then the owner cash up */
  perform tests.cs('s5', a1, jsonb_build_array(tests.it(v1, 1)), 'Wanjiru', '0733000222', d0 + 7, 0, nom, null);
  perform tests.cnt('c1', a1, 150000, 20000, '[]'::jsonb, null);
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.grab('prev_debt', format($$select public.get_cash_up_preview(%L::uuid, %L::date) ->> 'cash_debt_minor'$$, a1, d0));
  perform tests.grab('prev_expected', format($$select public.get_cash_up_preview(%L::uuid, %L::date) ->> 'expected_minor'$$, a1, d0));
  perform tests.run('cup', format($$select public.confirm_cash_up(%L::uuid, %L::date, 150000, 0, null, 0)$$, a1, d0));
end;
$body$;

reset role;

/* Make the count two hours old, because every row made in one test shares one clock */
update public.closing_counts set created_at = now() - interval '2 hours' where id = current_setting('test.c1')::uuid;

do $body$
declare
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  d0 date := (now() at time zone 'Africa/Nairobi')::date;
begin
  perform set_config('test.cash_fig', (public.cash_up_figures(a1, d0, d0) ->> 'cash_debt_minor'), true);
  perform set_config('test.s1_row', (select c.customer_phone || '/' || c.list_total_minor || '/' || (c.due_date = d0 + 14)::text || '/' || (c.sale_date = d0)::text from public.credit_sales c where c.id = current_setting('test.s1')::uuid), true);
  perform set_config('test.s1_pay', (select count(*)::text from public.debt_payments p where p.credit_sale_id = current_setting('test.s1')::uuid and p.amount_minor = 50000 and p.method = 'cash' and p.reverses_id is null), true);
  perform set_config('test.s2_phone', (select c.customer_phone from public.credit_sales c where c.id = current_setting('test.s2')::uuid), true);
  perform set_config('test.n_stock', (select sum(m.quantity_change)::text from public.stock_movements m where m.variant_id = 'c0000001-0000-4000-8000-000000000001'), true);
  perform set_config('test.n_rev', (select count(*)::text from public.stock_movements m where m.shop_id = a1 and m.reason = 'reversal'), true);
  perform set_config('test.n_sales', (select count(*)::text from public.credit_sales c where c.shop_id = a1), true);
  perform set_config('test.c1_row', (select c.counted_cash_minor || '/' || c.expected_cash_minor || '/' || c.cash_difference_minor || '/' || c.counted_mpesa_minor || '/' || c.expected_mpesa_minor || '/' || c.mpesa_difference_minor from public.closing_counts c where c.id = current_setting('test.c1')::uuid), true);
  perform set_config('test.cup_row', (select c.cash_debt_minor || '/' || c.expected_minor from public.cash_ups c where c.shop_id = a1 and c.voided_at is null), true);
end;
$body$;

set local role authenticated;

do $body$
declare
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  v1 constant uuid := 'c0000001-0000-4000-8000-000000000001';
  d0 date := (now() at time zone 'Africa/Nairobi')::date;
begin
  /* After the cash up: cash is locked, M-Pesa is not */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.pay('r_lock', current_setting('test.s5')::uuid, 'cash', 10000);
  perform tests.cs('r_lock_sale', a1, jsonb_build_array(tests.it(v1, 1)), 'Zawadi', '0744000333', d0 + 7, 10000, 'cash', null);
  perform tests.pay('p5', current_setting('test.s5')::uuid, 'mpesa', 10000);
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.run('vp_locked', format($$select public.void_debt_payment(%L::uuid, 'Wrong amount')$$, current_setting('test.pcash')));
  perform tests.grab('rep_cash_after', format($$select public.get_closing_count_report(%L::uuid, %L::date) -> 0 ->> 'cash_after_minor'$$, a1, d0));
  perform tests.grab('rep_mpesa_after', format($$select public.get_closing_count_report(%L::uuid, %L::date) -> 0 ->> 'mpesa_after_minor'$$, a1, d0));
  perform tests.grab('debts_end_n', format($$select jsonb_array_length(public.get_debts(%L::uuid) -> 'debts')::text$$, a1));
end;
$body$;

reset role;

/* Fixture proof */
select is((select count(*)::int from public.shop_members where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 3, 'fixture: alpha has three members');
select is((select count(*)::int from public.product_variants where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 1, 'fixture: alpha has one variant');

/* Structure and permissions */
select is((select count(*)::int from unnest(array[
  'public.add_credit_sale(uuid, jsonb, text, text, date, bigint, public.payment_method, text)',
  'public.add_debt_payment(uuid, public.payment_method, bigint)',
  'public.void_debt_payment(uuid, text)',
  'public.void_credit_sale(uuid, text)',
  'public.write_off_credit_sale(uuid, text)',
  'public.get_debts(uuid)',
  'public.set_shop_credit_limit(uuid, bigint)'
]) as f(sig) where has_function_privilege('anon', f.sig, 'execute')), 0, 'anon cannot run any debt function');
select is((select count(*)::int from unnest(array[
  'public.add_credit_sale(uuid, jsonb, text, text, date, bigint, public.payment_method, text)',
  'public.add_debt_payment(uuid, public.payment_method, bigint)',
  'public.void_debt_payment(uuid, text)',
  'public.void_credit_sale(uuid, text)',
  'public.write_off_credit_sale(uuid, text)',
  'public.get_debts(uuid)',
  'public.set_shop_credit_limit(uuid, bigint)'
]) as f(sig) where has_function_privilege('authenticated', f.sig, 'execute')), 7, 'signed in users can run the seven debt functions');
select is((select count(*)::int from unnest(array['anon', 'authenticated']) as r(rname) where has_function_privilege(r.rname::name, 'public.credit_sale_paid(uuid)', 'execute')), 0, 'nobody outside can run the internal balance helper');
select is((select count(*)::int from unnest(array['anon', 'authenticated']) as r(rname) cross join unnest(array['public.credit_sales', 'public.credit_sale_items', 'public.debt_payments']) as t(tname) where has_table_privilege(r.rname::name, t.tname, 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')), 0, 'anon and signed in users have no permission on the debt tables');
select is((select count(*)::int from pg_class where oid in ('public.credit_sales'::regclass, 'public.credit_sale_items'::regclass, 'public.debt_payments'::regclass) and relrowsecurity), 3, 'row security is on for the three debt tables');
select is((select count(*)::int from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('add_credit_sale', 'add_debt_payment', 'void_debt_payment', 'void_credit_sale', 'write_off_credit_sale', 'get_debts', 'set_shop_credit_limit', 'credit_sale_paid') and p.prosecdef and p.proconfig::text like '%search_path%'), 8, 'all eight new functions are security definer with a fixed search_path');
select is(current_setting('test.t_read1'), '42501', 'the owner cannot read credit sales directly');
select is(current_setting('test.t_read2'), '42501', 'the owner cannot read credit sale items directly');
select is(current_setting('test.t_read3'), '42501', 'the owner cannot read debt payments directly');
select is(current_setting('test.t_write'), '42501', 'the owner cannot write debt payments directly');

/* The credit limit */
select is(current_setting('test.s0'), 'ERR SF023', 'with no limit set a credit sale is refused');
select is(current_setting('test.lim_att'), '42501', 'an attendant cannot set the limit');
select is(current_setting('test.lim_mgr'), '42501', 'a manager cannot set the limit');
select is(current_setting('test.lim_out'), '42501', 'the owner of another shop cannot set the limit');
select is(current_setting('test.lim_neg'), '22023', 'a negative limit is refused');
select is(current_setting('test.lim_big'), '22023', 'a limit above the maximum is refused');
select is(current_setting('test.lim_ok'), 'ok', 'the owner can set the limit');
select is(current_setting('test.lim_read'), '400000', 'the limit was stored');

/* Breaking the credit sale input rules */
select is(current_setting('test.r_name'), 'ERR 22023', 'a one letter customer name is refused');
select is(current_setting('test.r_phone'), 'ERR 22023', 'a phone number that is not Kenyan is refused');
select is(current_setting('test.r_due_past'), 'ERR 22023', 'a due date in the past is refused');
select is(current_setting('test.r_due_far'), 'ERR 22023', 'a due date more than 180 days away is refused');
select is(current_setting('test.r_paid_all'), 'ERR 22023', 'a sale paid in full is not a credit sale');
select is(current_setting('test.r_nomethod'), 'ERR 22023', 'an amount paid now with no method is refused');
select is(current_setting('test.r_noitems'), 'ERR 22023', 'a credit sale with no items is refused');
select is(current_setting('test.r_dup'), 'ERR 22023', 'the same variant twice is refused');
select is(current_setting('test.r_stock'), 'ERR SF001', 'more than the stock is refused');
select is(current_setting('test.r_cross'), 'ERR SF002', 'a variant of another shop is refused');
select is(current_setting('test.r_limit'), 'ERR SF023', 'a sale above the limit is refused');

/* Credit sales that work */
select isnt(left(current_setting('test.s1'), 3), 'ERR', 'an attendant can sell on credit with a cash part paid now');
select isnt(left(current_setting('test.s2'), 3), 'ERR', 'a second sale to the same customer up to the limit works');
select isnt(left(current_setting('test.s4'), 3), 'ERR', 'a sale to another customer works');
select is(current_setting('test.r_limit2'), 'ERR SF023', 'the same customer in another phone format counts towards one limit');

/* What was stored */
select is(current_setting('test.s1_row'), '254712345678/150000/true/true', 'the phone was normalised and the total came from the price list');
select is(current_setting('test.s1_pay'), '1', 'the amount paid now is a cash payment row');
select is(current_setting('test.s2_phone'), '254712345678', 'a plus 254 number is stored the same way');
select is(current_setting('test.n_stock'), '6', 'stock went down for each sale and came back for the cancelled one');
select is(current_setting('test.n_rev'), '1', 'cancelling wrote one reversal row');
select is(current_setting('test.n_sales'), '4', 'only the four good credit sales exist');

/* Payments */
select isnt(left(current_setting('test.pm1'), 3), 'ERR', 'an attendant can record an M-Pesa payment');
select is(current_setting('test.r_over'), 'ERR SF024', 'a payment above the balance is refused');
select is(current_setting('test.r_zero'), 'ERR 22023', 'a zero payment is refused');
select is(current_setting('test.r_pmeth'), 'ERR 22023', 'a payment with no method is refused');
select is(current_setting('test.r_out'), 'ERR 42501', 'the owner of another shop cannot record a payment');
select is(current_setting('test.r_unknown'), 'ERR 42501', 'an unknown debt gives the same refusal');
select isnt(left(current_setting('test.p2'), 3), 'ERR', 'a part payment on the second debt works');
select isnt(left(current_setting('test.pcash'), 3), 'ERR', 'a cash payment that clears the balance works');
select is(current_setting('test.r_closed'), 'ERR SF025', 'a payment on a paid debt is refused');

/* Who sees what */
select is(current_setting('test.d_att_n'), '3', 'an attendant sees the three open debts');
select is(current_setting('test.d_att_phone'), 'null', 'an attendant does not see phone numbers');
select is(current_setting('test.d_att_pay'), '0', 'an attendant does not see the payment history');
select is(current_setting('test.d_mgr_phone'), '254722000111', 'a manager sees phone numbers');
select is(current_setting('test.d_own_n'), '3', 'the owner sees the three open debts');
select is(current_setting('test.d_own_pay_n'), '2', 'the owner sees both payments of the first debt');
select is(current_setting('test.d_own_bal'), '70000', 'the balance is the total minus the payments');
select is(current_setting('test.d_out'), '42501', 'the owner of another shop cannot read the debts');

/* Owner only actions */
select is(current_setting('test.vp_att'), '42501', 'an attendant cannot reverse a payment');
select is(current_setting('test.vp_short'), '22023', 'a reversal needs a reason');
select is(current_setting('test.vp_ok'), 'ok', 'the owner can reverse an M-Pesa payment');
select is(current_setting('test.vp_again'), 'SF017', 'a payment can be reversed only once');
select is(current_setting('test.vp_rev'), '22023', 'a reversal cannot be reversed');
select is(current_setting('test.vs_paid'), 'SF026', 'a credit sale with payments cannot be cancelled');
select is(current_setting('test.vs_att'), '42501', 'an attendant cannot cancel a credit sale');
select is(current_setting('test.vs_short'), '22023', 'cancelling needs a reason');
select is(current_setting('test.vs_ok'), 'ok', 'the owner can cancel a credit sale with no payments');
select is(current_setting('test.vs_again'), 'SF017', 'a credit sale can be cancelled only once');
select is(current_setting('test.wo_att'), '42501', 'an attendant cannot write off a debt');
select is(current_setting('test.wo_short'), '22023', 'writing off needs a reason');
select is(current_setting('test.wo_ok'), 'ok', 'the owner can write off a debt');
select is(current_setting('test.wo_again'), 'SF025', 'a written off debt cannot be written off again');
select is(current_setting('test.r_off'), 'ERR SF025', 'a payment on a written off debt is refused');

/* Cash up and closing count */
select is(current_setting('test.cash_fig'), '150000', 'the shared cash figures include cash debt payments');
select is(current_setting('test.prev_debt'), '150000', 'the cash up preview shows the debt cash');
select is(current_setting('test.prev_expected'), '150000', 'the expected cash includes the debt cash');
select is(current_setting('test.cup'), 'ok', 'the owner can confirm a cash up that includes debt cash');
select isnt(left(current_setting('test.c1'), 3), 'ERR', 'a closing count with debt payments can be saved');
select is(current_setting('test.c1_row'), '150000/150000/0/20000/20000/0', 'the closing count expects the debt cash and the debt M-Pesa');
select is(current_setting('test.cup_row'), '150000/150000', 'the cash up row stores the debt cash and the expected cash');

/* The day lock */
select is(current_setting('test.r_lock'), 'ERR SF019', 'a cash debt payment is refused after the cash up');
select is(current_setting('test.r_lock_sale'), 'ERR SF019', 'a credit sale with cash paid now is refused after the cash up');
select isnt(left(current_setting('test.p5'), 3), 'ERR', 'an M-Pesa debt payment is still allowed after the cash up');
select is(current_setting('test.vp_locked'), 'SF019', 'a cash payment on a counted day cannot be reversed');

/* The owner report */
select is(current_setting('test.rep_cash_after'), '150000', 'the report counts cash debt payments made after the count');
select is(current_setting('test.rep_mpesa_after'), '30000', 'the report counts M-Pesa debt payments made after the count');
select is(current_setting('test.debts_end_n'), '1', 'only the fifth debt is still open at the end');

select * from finish();

rollback;
