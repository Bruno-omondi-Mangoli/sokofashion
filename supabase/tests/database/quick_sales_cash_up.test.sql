/*
  Chunk 36: tests that try to break quick sales, stock, cash up and the day lock.
  Shops: alpha (1111 owner, 2222 manager, 3333 attendant), beta (4444 owner).
  Alpha variants: V1 Dress M 150000 (stock 10), V2 Dress L 200000 (stock 3),
  V3 Sandals 50000 draft product (stock 5), V4 archived product (5), V6 inactive variant (5).
  Beta variant V5 (stock 5). Beta also has an old cash up (float 40000, two days ago)
  and a cash expense of 3000 yesterday, to prove the float carries over.
  Alpha orders: O1 30000 and O2 20000, both unpaid.
  Story for alpha today: q1 cash 500000 (attendant), q2 M-Pesa 140000 with a discount (attendant),
  q3 cash 50000 (manager), cash order O1 30000, cash expense 5000. First cash up with a float of
  100000 expects 675000. Then the day is locked, tested, cancelled, and counted again with q5.
*/

begin;

select plan(122);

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

/* Runs add_quick_sale and stores the new id, or ERR plus the error code */
create function tests.sell(k text, shop uuid, items jsonb, method text, received bigint, note text)
returns void
language plpgsql
as $$
begin
  perform set_config(
    'test.' || k,
    public.add_quick_sale(shop, items, method::public.payment_method, received, note)::text,
    true
  );
exception when others then
  perform set_config('test.' || k, 'ERR ' || sqlstate, true);
end;
$$;

/* Runs any statement and stores ok, or the error code */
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

/* Runs a statement that returns one text value and stores it, or ERR plus the error code */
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

/* Setup as the database administrator */
insert into auth.users (id, email, email_confirmed_at) values
  ('11111111-1111-4111-8111-111111111111', 'qs-owner@example.test', now()),
  ('22222222-2222-4222-8222-222222222222', 'qs-manager@example.test', now()),
  ('33333333-3333-4333-8333-333333333333', 'qs-attendant@example.test', now()),
  ('44444444-4444-4444-8444-444444444444', 'qs-beta@example.test', now());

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
  ('b0000001-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'shoes', 'Sandals', 50000, 'KES', 'draft', now(), now()),
  ('b0000001-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'clothes', 'Old coat', 80000, 'KES', 'archived', now(), now()),
  ('b0000001-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'bags', 'Beta bag', 10000, 'KES', 'active', now(), now());

insert into public.product_variants (id, shop_id, product_id, size, colour, price_minor, is_active, created_at, updated_at) values
  ('c0000001-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'M', 'Red', null, true, now(), now()),
  ('c0000001-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'L', 'Red', 200000, true, now(), now()),
  ('c0000001-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000002', '40', null, null, true, now(), now()),
  ('c0000001-0000-4000-8000-000000000004', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000003', 'S', null, null, true, now(), now()),
  ('c0000001-0000-4000-8000-000000000005', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'b0000001-0000-4000-8000-000000000004', 'One', null, null, true, now(), now()),
  ('c0000001-0000-4000-8000-000000000006', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'b0000001-0000-4000-8000-000000000001', 'XL', 'Red', null, false, now(), now());

insert into public.stock_movements (shop_id, variant_id, quantity_change, reason, created_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c0000001-0000-4000-8000-000000000001', 10, 'opening', now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c0000001-0000-4000-8000-000000000002', 3, 'opening', now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c0000001-0000-4000-8000-000000000003', 5, 'opening', now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c0000001-0000-4000-8000-000000000004', 5, 'opening', now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'c0000001-0000-4000-8000-000000000005', 5, 'opening', now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'c0000001-0000-4000-8000-000000000006', 5, 'opening', now());

insert into public.orders (id, shop_id, reference, status, buyer_name, buyer_phone, delivery_method, delivery_note, currency_code, subtotal_minor, delivery_fee_minor, total_minor, expires_at) values
  ('ffffffff-ffff-4fff-8fff-fffffffffff1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-ABC234', 'awaiting_payment', 'Buyer One', '254711111101', 'pickup', null, 'KES', 30000, 0, 30000, now() + interval '5 hours'),
  ('ffffffff-ffff-4fff-8fff-fffffffffff2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-BCD234', 'awaiting_payment', 'Buyer Two', '254711111102', 'pickup', null, 'KES', 20000, 0, 20000, now() + interval '5 hours');

insert into public.cash_ups (id, shop_id, up_to_date, from_date, opening_float_minor, cash_orders_minor, cash_quick_minor, cash_expenses_minor, expected_minor, counted_minor, difference_minor, taken_out_minor, next_float_minor) values
  ('dddddddd-dddd-4ddd-8ddd-ddddddddddd1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
   (now() at time zone 'Africa/Nairobi')::date - 2, (now() at time zone 'Africa/Nairobi')::date - 2,
   40000, 0, 0, 0, 40000, 40000, 0, 0, 40000);

insert into public.expenses (shop_id, category, amount_minor, spent_on, paid_from, note, created_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'transport', 3000, (now() at time zone 'Africa/Nairobi')::date - 1, 'cash', null, now());

set local session_replication_role = origin;

set local role authenticated;

do $body$
declare
  d0 date := (now() at time zone 'Africa/Nairobi')::date;
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  a2 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2';
  a9 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa9';
  v1 constant uuid := 'c0000001-0000-4000-8000-000000000001';
  v2 constant uuid := 'c0000001-0000-4000-8000-000000000002';
  v3 constant uuid := 'c0000001-0000-4000-8000-000000000003';
  v4 constant uuid := 'c0000001-0000-4000-8000-000000000004';
  v5 constant uuid := 'c0000001-0000-4000-8000-000000000005';
  v6 constant uuid := 'c0000001-0000-4000-8000-000000000006';
begin
  /* The attendant: sells, tries to break the sale rules, cannot touch cash ups */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.sell('q1', a1, jsonb_build_array(tests.it(v1, 2), tests.it(v2, 1)), 'cash', 500000, null);
  perform tests.sell('q_nonote', a1, jsonb_build_array(tests.it(v1, 1)), 'cash', 100000, null);
  perform tests.sell('q2', a1, jsonb_build_array(tests.it(v1, 1)), 'mpesa', 140000, 'Bargained down');
  perform tests.sell('q_more', a1, jsonb_build_array(tests.it(v1, 1)), 'cash', 150001, null);
  perform tests.sell('q_stock', a1, jsonb_build_array(tests.it(v2, 5)), 'cash', 1000000, null);
  perform tests.sell('q_cross', a1, jsonb_build_array(tests.it(v5, 1)), 'cash', 10000, null);
  perform tests.sell('q_arch', a1, jsonb_build_array(tests.it(v4, 1)), 'cash', 80000, null);
  perform tests.sell('q_inactive', a1, jsonb_build_array(tests.it(v6, 1)), 'cash', 150000, null);
  perform tests.sell('q_dup', a1, jsonb_build_array(tests.it(v1, 1), tests.it(v1, 1)), 'cash', 300000, null);
  perform tests.sell('q_empty', a1, '[]'::jsonb, 'cash', 1000, null);
  perform tests.sell('q_qty51', a1, jsonb_build_array(tests.it(v1, 51)), 'cash', 7650000, null);
  perform tests.sell('q_qty0', a1, jsonb_build_array(tests.it(v1, 0)), 'cash', 1000, null);
  perform tests.sell('q_nomethod', a1, jsonb_build_array(tests.it(v1, 1)), null, 150000, null);
  perform tests.sell('q_zero', a1, jsonb_build_array(tests.it(v1, 1)), 'cash', 0, null);
  perform tests.grab('sellable_att', format($$select jsonb_array_length(public.list_sellable_variants(%L::uuid))::text$$, a1));
  perform tests.run('prev_att', format($$select public.get_cash_up_preview(%L::uuid, %L::date)$$, a1, d0));
  perform tests.run('conf_att', format($$select public.confirm_cash_up(%L::uuid, %L::date, 1000, 0, null, 0)$$, a1, d0));
  perform tests.run('vq1_att', format($$select public.void_quick_sale(%L::uuid, 'Not allowed')$$, current_setting('test.q1')));
  perform tests.run('cashord', $$select public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff1', 30000)$$);

  /* The manager: sells, adds a cash expense, cannot do cash ups or cancel sales */
  perform tests.act('22222222-2222-4222-8222-222222222222');
  perform tests.sell('q3', a1, jsonb_build_array(tests.it(v3, 1)), 'cash', 50000, null);
  perform tests.grab('e1', format($$select public.add_expense(%L::uuid, 'transport', 5000, %L::date, 'cash', null)::text$$, a1, d0));
  perform tests.run('prev_mgr', format($$select public.get_cash_up_preview(%L::uuid, %L::date)$$, a1, d0));
  perform tests.run('conf_mgr', format($$select public.confirm_cash_up(%L::uuid, %L::date, 1000, 0, null, 0)$$, a1, d0));
  perform tests.run('vq1_mgr', format($$select public.void_quick_sale(%L::uuid, 'Not allowed')$$, current_setting('test.q1')));
  perform tests.grab('n_q_mgr', 'select count(*)::text from public.quick_sales');

  /* The attendant again: sees only the sales made by the attendant */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.grab('n_q_att', 'select count(*)::text from public.quick_sales');
  perform tests.grab('n_items_att', 'select count(*)::text from public.quick_sale_items');

  /* The owner: previews, breaks the cash up rules, then counts the cash */
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.grab('prev1', format($$select public.get_cash_up_preview(%L::uuid, %L::date)::text$$, a1, d0));
  perform tests.run('prev_future', format($$select public.get_cash_up_preview(%L::uuid, %L::date)$$, a1, d0 + 1));
  perform tests.run('prev_old', format($$select public.get_cash_up_preview(%L::uuid, %L::date)$$, a1, d0 - 8));
  perform tests.run('conf_nofloat', format($$select public.confirm_cash_up(%L::uuid, %L::date, 675000, 0, null, null)$$, a1, d0));
  perform tests.run('conf_nonote', format($$select public.confirm_cash_up(%L::uuid, %L::date, 674000, 0, null, 100000)$$, a1, d0));
  perform tests.run('conf_takenover', format($$select public.confirm_cash_up(%L::uuid, %L::date, 675000, 675001, null, 100000)$$, a1, d0));
  perform tests.run('conf_future', format($$select public.confirm_cash_up(%L::uuid, %L::date, 675000, 0, null, 100000)$$, a1, d0 + 1));
  perform tests.run('conf_old', format($$select public.confirm_cash_up(%L::uuid, %L::date, 675000, 0, null, 100000)$$, a1, d0 - 8));
  perform tests.run('conf_negative', format($$select public.confirm_cash_up(%L::uuid, %L::date, -1, 0, null, 100000)$$, a1, d0));
  perform tests.run('conf_unknown', format($$select public.confirm_cash_up(%L::uuid, %L::date, 1000, 0, null, 0)$$, a9, d0));
  perform tests.grab('cu1', format($$select public.confirm_cash_up(%L::uuid, %L::date, 675000, 500000, null, 100000)::text$$, a1, d0));
  perform tests.run('conf_again', format($$select public.confirm_cash_up(%L::uuid, %L::date, 675000, 0, null, 100000)$$, a1, d0));
  perform tests.grab('n_cu_owner', 'select count(*)::text from public.cash_ups');

  /* The attendant and the manager read no cash ups */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.grab('n_cu_att', 'select count(*)::text from public.cash_ups');
  perform tests.act('22222222-2222-4222-8222-222222222222');
  perform tests.grab('n_cu_mgr', 'select count(*)::text from public.cash_ups');

  /* The owner of beta: an outsider to alpha */
  perform tests.act('44444444-4444-4444-8444-444444444444');
  perform tests.sell('q_out', a1, jsonb_build_array(tests.it(v1, 1)), 'cash', 150000, null);
  perform tests.run('prev_out', format($$select public.get_cash_up_preview(%L::uuid, %L::date)$$, a1, d0));
  perform tests.run('conf_out', format($$select public.confirm_cash_up(%L::uuid, %L::date, 1000, 0, null, 0)$$, a1, d0));
  perform tests.run('sellable_out', format($$select public.list_sellable_variants(%L::uuid)$$, a1));
  perform tests.run('vcu_out', format($$select public.void_cash_up(%L::uuid, 'Not mine to cancel')$$, (current_setting('test.cu1')::jsonb ->> 'id')));
  perform tests.grab('n_q_out', 'select count(*)::text from public.quick_sales');
  perform tests.grab('n_cu_out', format($$select count(*)::text from public.cash_ups where shop_id = %L::uuid$$, a1));

  /* The day is locked: cash writes are refused, M-Pesa still works */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.sell('q_lock_cash', a1, jsonb_build_array(tests.it(v3, 1)), 'cash', 50000, null);
  perform tests.run('lock_order', $$select public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff2', 20000)$$);
  perform tests.sell('q4', a1, jsonb_build_array(tests.it(v3, 1)), 'mpesa', 50000, null);
  perform tests.act('22222222-2222-4222-8222-222222222222');
  perform tests.run('lock_exp', format($$select public.add_expense(%L::uuid, 'transport', 1000, %L::date, 'cash', null)$$, a1, d0));
  perform tests.run('lock_exp_back', format($$select public.add_expense(%L::uuid, 'transport', 1000, %L::date, 'cash', null)$$, a1, d0 - 3));
  perform tests.run('mpesa_exp', format($$select public.add_expense(%L::uuid, 'transport', 1000, %L::date, 'mpesa', null)$$, a1, d0));
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.run('vq1_lock', format($$select public.void_quick_sale(%L::uuid, 'Customer returned it')$$, current_setting('test.q1')));
  perform tests.run('ve1_lock', format($$select public.void_expense(%L::uuid, 'Entered by mistake')$$, current_setting('test.e1')));
  perform tests.run('vq2_ok', format($$select public.void_quick_sale(%L::uuid, 'Customer returned it')$$, current_setting('test.q2')));
  perform tests.run('vq2_again', format($$select public.void_quick_sale(%L::uuid, 'Customer returned it')$$, current_setting('test.q2')));
  perform tests.grab('s_closed', format($$select public.get_daily_summary(%L::uuid, %L::date)::text$$, a1, d0));

  /* Cancelling the cash up: only the owner, only with a reason, only once */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.run('vcu_att', format($$select public.void_cash_up(%L::uuid, 'Not allowed')$$, (current_setting('test.cu1')::jsonb ->> 'id')));
  perform tests.act('22222222-2222-4222-8222-222222222222');
  perform tests.run('vcu_mgr', format($$select public.void_cash_up(%L::uuid, 'Not allowed')$$, (current_setting('test.cu1')::jsonb ->> 'id')));
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.run('vcu_unknown', $$select public.void_cash_up('dddddddd-dddd-4ddd-8ddd-ddddddddddff', 'No such cash up')$$);
  perform tests.run('vcu_short', format($$select public.void_cash_up(%L::uuid, 'x')$$, (current_setting('test.cu1')::jsonb ->> 'id')));
  perform tests.run('vcu_ok', format($$select public.void_cash_up(%L::uuid, 'Counted too early')$$, (current_setting('test.cu1')::jsonb ->> 'id')));
  perform tests.run('vcu_again', format($$select public.void_cash_up(%L::uuid, 'Counted too early')$$, (current_setting('test.cu1')::jsonb ->> 'id')));
  perform tests.grab('s_open', format($$select public.get_daily_summary(%L::uuid, %L::date)::text$$, a1, d0));

  /* The day is open again: a cash sale works, then the cash is counted with a shortage */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.sell('q5', a1, jsonb_build_array(tests.it(v3, 1)), 'cash', 50000, null);
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.grab('cu2', format($$select public.confirm_cash_up(%L::uuid, %L::date, 720000, 0, 'Short after change', 100000)::text$$, a1, d0));
  perform tests.grab('s_final', format($$select public.get_daily_summary(%L::uuid, %L::date)::text$$, a1, d0));
  perform tests.act('22222222-2222-4222-8222-222222222222');
  perform tests.grab('s_mgr', format($$select public.get_daily_summary(%L::uuid, %L::date)::text$$, a1, d0));
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.run('s_att', format($$select public.get_daily_summary(%L::uuid, %L::date)$$, a1, d0));

  /* Callers with no session */
  perform tests.act('');
  perform tests.sell('q_none', a1, jsonb_build_array(tests.it(v1, 1)), 'cash', 150000, null);
  perform tests.run('prev_none', format($$select public.get_cash_up_preview(%L::uuid, %L::date)$$, a1, d0));

  /* The owner of an unknown shop for a sale */
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.sell('q_unknown', a9, jsonb_build_array(tests.it(v1, 1)), 'cash', 150000, null);

  /* Beta: the float carries over from the old cash up */
  perform tests.act('44444444-4444-4444-8444-444444444444');
  perform tests.grab('prev_beta', format($$select public.get_cash_up_preview(%L::uuid, %L::date)::text$$, a2, d0));
  perform tests.run('prev_beta_old', format($$select public.get_cash_up_preview(%L::uuid, %L::date)$$, a2, d0 - 2));
  perform tests.grab('cb', format($$select public.confirm_cash_up(%L::uuid, %L::date, 37000, 0, null, null)::text$$, a2, d0));
  perform tests.run('vcu_notlatest', $$select public.void_cash_up('dddddddd-dddd-4ddd-8ddd-ddddddddddd1', 'Wrong one')$$);
end;
$body$;

reset role;

do $body$
begin
  perform set_config('test.v1', (select coalesce(sum(quantity_change), 0)::text from public.stock_movements where variant_id = 'c0000001-0000-4000-8000-000000000001'), true);
  perform set_config('test.v2', (select coalesce(sum(quantity_change), 0)::text from public.stock_movements where variant_id = 'c0000001-0000-4000-8000-000000000002'), true);
  perform set_config('test.v3', (select coalesce(sum(quantity_change), 0)::text from public.stock_movements where variant_id = 'c0000001-0000-4000-8000-000000000003'), true);
  perform set_config('test.v46', (select coalesce(sum(quantity_change), 0)::text from public.stock_movements where variant_id = 'c0000001-0000-4000-8000-000000000004') || '/' || (select coalesce(sum(quantity_change), 0)::text from public.stock_movements where variant_id = 'c0000001-0000-4000-8000-000000000006'), true);
  perform set_config('test.v5', (select coalesce(sum(quantity_change), 0)::text from public.stock_movements where variant_id = 'c0000001-0000-4000-8000-000000000005'), true);
  perform set_config('test.att_moves', (select count(*)::text from public.stock_movements where reason = 'sale' and note = 'quick sale' and created_by = '33333333-3333-4333-8333-333333333333'), true);
  perform set_config('test.n_sales', (select count(*)::text from public.quick_sales where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), true);
  perform set_config('test.n_items', (select count(*)::text from public.quick_sale_items where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), true);
  perform set_config('test.n_rev', (select count(*)::text from public.stock_movements where reason = 'reversal' and shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), true);
  perform set_config('test.rev_link', (select count(*)::text from public.stock_movements r join public.quick_sale_items i on i.stock_movement_id = r.reverses_id where i.quick_sale_id = current_setting('test.q2')::uuid and r.reason = 'reversal'), true);
  perform set_config('test.q1_row', (select q.list_total_minor || '/' || q.received_minor || '/' || q.method::text || '/' || q.sale_date::text || '/' || q.created_by::text from public.quick_sales q where q.id = current_setting('test.q1')::uuid), true);
  perform set_config('test.q2_row', (select q.list_total_minor || '/' || q.received_minor || '/' || q.method::text || '/' || q.note from public.quick_sales q where q.id = current_setting('test.q2')::uuid), true);
  perform set_config('test.cu1_row', (select c.opening_float_minor || '/' || c.cash_orders_minor || '/' || c.cash_quick_minor || '/' || c.cash_expenses_minor || '/' || c.expected_minor || '/' || c.counted_minor || '/' || c.difference_minor from public.cash_ups c where c.id = (current_setting('test.cu1')::jsonb ->> 'id')::uuid), true);
  perform set_config('test.cu1_void', (select c.voided_by::text || '/' || c.void_reason from public.cash_ups c where c.id = (current_setting('test.cu1')::jsonb ->> 'id')::uuid), true);
  perform set_config('test.cu2_row', (select c.expected_minor || '/' || c.counted_minor || '/' || c.difference_minor || '/' || c.note || '/' || c.next_float_minor from public.cash_ups c where c.id = (current_setting('test.cu2')::jsonb ->> 'id')::uuid), true);
  perform set_config('test.cu_totals', (select count(*)::text || '/' || count(*) filter (where voided_at is null)::text from public.cash_ups where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), true);
  perform set_config('test.o1_state', (select o.status::text || '/' || o.paid_method::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff1'), true);
  perform set_config('test.o2_state', (select o.status::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff2'), true);
end;
$body$;

/* Fixture proof */
select is((select count(*)::int from public.product_variants where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 5, 'fixture: alpha has five variants');
select is((select coalesce(sum(quantity_change), 0)::int from public.stock_movements where variant_id = 'c0000001-0000-4000-8000-000000000001' and reason = 'opening'), 10, 'fixture: the dress M starts with 10 in stock');

/* Permissions */
select is(has_function_privilege('anon', 'public.add_quick_sale(uuid, jsonb, public.payment_method, bigint, text)', 'execute'), false, 'anon cannot add a quick sale');
select is(has_function_privilege('anon', 'public.void_quick_sale(uuid, text)', 'execute'), false, 'anon cannot cancel a quick sale');
select is(has_function_privilege('anon', 'public.list_sellable_variants(uuid)', 'execute'), false, 'anon cannot list sellable items');
select is(has_function_privilege('anon', 'public.get_cash_up_preview(uuid, date)', 'execute'), false, 'anon cannot preview a cash up');
select is(has_function_privilege('anon', 'public.confirm_cash_up(uuid, date, bigint, bigint, text, bigint)', 'execute'), false, 'anon cannot confirm a cash up');
select is(has_function_privilege('anon', 'public.void_cash_up(uuid, text)', 'execute'), false, 'anon cannot cancel a cash up');
select is(has_function_privilege('authenticated', 'public.add_quick_sale(uuid, jsonb, public.payment_method, bigint, text)', 'execute'), true, 'authenticated can run add_quick_sale');
select is(has_function_privilege('authenticated', 'public.confirm_cash_up(uuid, date, bigint, bigint, text, bigint)', 'execute'), true, 'authenticated can run confirm_cash_up');
select is(has_function_privilege('authenticated', 'public.cash_locked_through(uuid)', 'execute'), false, 'nobody outside can run the lock helper');
select is(has_function_privilege('authenticated', 'public.cash_up_figures(uuid, date, date)', 'execute'), false, 'nobody outside can run the figures helper');
select is(has_table_privilege('anon', 'public.quick_sales', 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE'), false, 'anon has no permission on quick sales');
select is(has_table_privilege('anon', 'public.cash_ups', 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE'), false, 'anon has no permission on cash ups');
select is(has_table_privilege('anon', 'public.quick_sale_items', 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE'), false, 'anon has no permission on quick sale items');
select is(has_table_privilege('authenticated', 'public.quick_sales', 'INSERT,UPDATE,DELETE,TRUNCATE'), false, 'authenticated cannot write quick sales directly');
select is(has_table_privilege('authenticated', 'public.quick_sale_items', 'INSERT,UPDATE,DELETE,TRUNCATE'), false, 'authenticated cannot write quick sale items directly');
select is(has_table_privilege('authenticated', 'public.cash_ups', 'INSERT,UPDATE,DELETE,TRUNCATE'), false, 'authenticated cannot write cash ups directly');
select is((select relrowsecurity from pg_class where oid = 'public.quick_sales'::regclass), true, 'row security is on for quick sales');
select is((select relrowsecurity from pg_class where oid = 'public.quick_sale_items'::regclass), true, 'row security is on for quick sale items');
select is((select relrowsecurity from pg_class where oid = 'public.cash_ups'::regclass), true, 'row security is on for cash ups');

/* Quick sales */
select isnt(left(current_setting('test.q1'), 3), 'ERR', 'an attendant can record a quick sale');
select is(current_setting('test.q_nonote'), 'ERR 22023', 'a lower amount without a note is refused');
select isnt(left(current_setting('test.q2'), 3), 'ERR', 'a lower amount with a note is accepted');
select is(current_setting('test.q_more'), 'ERR 22023', 'receiving more than the list price is refused');
select is(current_setting('test.q_stock'), 'ERR SF001', 'selling more than the stock is refused');
select is(current_setting('test.q_cross'), 'ERR SF002', 'an item of another shop cannot be sold');
select is(current_setting('test.q_arch'), 'ERR SF002', 'an item of an archived product cannot be sold');
select is(current_setting('test.q_inactive'), 'ERR SF002', 'a switched off variant cannot be sold');
select is(current_setting('test.q_dup'), 'ERR 22023', 'the same variant twice is refused');
select is(current_setting('test.q_empty'), 'ERR 22023', 'an empty item list is refused');
select is(current_setting('test.q_qty51'), 'ERR 22023', 'a quantity above 50 is refused');
select is(current_setting('test.q_qty0'), 'ERR 22023', 'a quantity of zero is refused');
select is(current_setting('test.q_nomethod'), 'ERR 22023', 'a sale without a payment method is refused');
select is(current_setting('test.q_zero'), 'ERR 22023', 'receiving nothing is refused');
select isnt(left(current_setting('test.q3'), 3), 'ERR', 'a manager can record a quick sale');
select is(current_setting('test.q_out'), 'ERR 42501', 'the owner of another shop cannot record a quick sale');
select is(current_setting('test.q_none'), 'ERR 42501', 'a caller with no session cannot record a quick sale');
select is(current_setting('test.q_unknown'), 'ERR 42501', 'an unknown shop gives the same refusal');
select is(current_setting('test.q1_row'), '500000/500000/cash/' || ((now() at time zone 'Africa/Nairobi')::date)::text || '/33333333-3333-4333-8333-333333333333', 'the database worked out the list price and stored who sold it');
select is(current_setting('test.q2_row'), '150000/140000/mpesa/Bargained down', 'the lowered price keeps the list price and the note');
select is(current_setting('test.sellable_att'), '3', 'the sellable list holds only active variants of sellable products');
select is(current_setting('test.sellable_out'), '42501', 'the owner of another shop cannot list the sellable items');
select is(current_setting('test.n_q_att'), '2', 'an attendant sees only the quick sales they made');
select is(current_setting('test.n_q_mgr'), '3', 'a manager sees all quick sales');
select is(current_setting('test.n_items_att'), '3', 'an attendant sees the items of their own sales only');
select is(current_setting('test.n_q_out'), '0', 'the owner of another shop sees no quick sales');
select is(current_setting('test.vq1_att'), '42501', 'an attendant cannot cancel a quick sale');
select is(current_setting('test.vq1_mgr'), '42501', 'a manager cannot cancel a quick sale');

/* Stock */
select is(current_setting('test.v1'), '8', 'dress M: 10 minus 2 minus 1 plus 1 returned');
select is(current_setting('test.v2'), '2', 'dress L went down by one');
select is(current_setting('test.v3'), '2', 'sandals went down by three');
select is(current_setting('test.v46'), '5/5', 'refused sales did not touch the archived and switched off variants');
select is(current_setting('test.v5'), '5', 'the stock of another shop did not change');
select is(current_setting('test.att_moves'), '5', 'the stock rows name the attendant who sold');
select is(current_setting('test.n_sales'), '5', 'refused sales left no quick sale rows behind');
select is(current_setting('test.n_items'), '6', 'every sold line has its own item row');
select is(current_setting('test.n_rev'), '1', 'only the cancelled sale gave stock back');
select is(current_setting('test.rev_link'), '1', 'the reversal points at the original sale row');

/* Who may do a cash up */
select is(current_setting('test.prev_att'), '42501', 'an attendant cannot preview a cash up');
select is(current_setting('test.prev_mgr'), '42501', 'a manager cannot preview a cash up');
select is(current_setting('test.conf_att'), '42501', 'an attendant cannot confirm a cash up');
select is(current_setting('test.conf_mgr'), '42501', 'a manager cannot confirm a cash up');
select is(current_setting('test.conf_out'), '42501', 'the owner of another shop cannot confirm a cash up');
select is(current_setting('test.prev_out'), '42501', 'the owner of another shop cannot preview a cash up');
select is(current_setting('test.conf_unknown'), '42501', 'an unknown shop gives the same refusal');
select is(current_setting('test.prev_none'), '42501', 'a caller with no session cannot preview a cash up');

/* The expected cash */
select is((current_setting('test.prev1')::jsonb ->> 'first_cash_up') || '/' || (current_setting('test.prev1')::jsonb ->> 'opening_float_minor'), 'true/0', 'the first cash up starts with no float');
select is(current_setting('test.prev1')::jsonb ->> 'expected_minor', '575000', 'expected cash is cash orders plus cash quick sales minus cash expenses');
select is((current_setting('test.prev1')::jsonb ->> 'cash_orders_minor') || '/' || (current_setting('test.prev1')::jsonb ->> 'cash_quick_minor') || '/' || (current_setting('test.prev1')::jsonb ->> 'cash_expenses_minor'), '30000/550000/5000', 'each cash part adds up and M-Pesa is left out');
select is((current_setting('test.prev1')::jsonb ->> 'discounts_minor') || '/' || (current_setting('test.prev1')::jsonb ->> 'quick_count'), '10000/3', 'the discount and the number of quick sales are shown');
select is(current_setting('test.prev_future'), '22023', 'a future day is refused');
select is(current_setting('test.prev_old'), '22023', 'a day more than 7 days back is refused');

/* Confirming a cash up */
select is(current_setting('test.conf_nofloat'), '22023', 'the first cash up needs the starting cash');
select is(current_setting('test.conf_nonote'), '22023', 'a difference needs a note');
select is(current_setting('test.conf_takenover'), '22023', 'taking out more than was counted is refused');
select is(current_setting('test.conf_future'), '22023', 'confirming a future day is refused');
select is(current_setting('test.conf_old'), '22023', 'confirming a day more than 7 days back is refused');
select is(current_setting('test.conf_negative'), '22023', 'a negative count is refused');
select is((current_setting('test.cu1')::jsonb ->> 'expected_minor') || '/' || (current_setting('test.cu1')::jsonb ->> 'next_float_minor') || '/' || (current_setting('test.cu1')::jsonb ->> 'difference_minor'), '675000/175000/0', 'the owner can confirm and the next float is counted minus taken out');
select is(current_setting('test.cu1_row'), '100000/30000/550000/5000/675000/675000/0', 'the stored cash up holds the figures the database worked out');
select is(current_setting('test.conf_again'), 'SF020', 'the same day cannot be counted twice');
select is(current_setting('test.n_cu_att'), '0', 'an attendant reads no cash ups');
select is(current_setting('test.n_cu_mgr'), '0', 'a manager reads no cash ups');
select is(current_setting('test.n_cu_owner'), '1', 'the owner reads the cash up');
select is(current_setting('test.n_cu_out'), '0', 'the owner of another shop reads none of them');

/* The day lock */
select is(current_setting('test.q_lock_cash'), 'ERR SF019', 'a cash quick sale on a counted day is refused');
select is(current_setting('test.lock_order'), 'SF019', 'a cash payment on a counted day is refused');
select isnt(left(current_setting('test.q4'), 3), 'ERR', 'an M-Pesa quick sale is still allowed on a counted day');
select is(current_setting('test.lock_exp'), 'SF019', 'a cash expense on a counted day is refused');
select is(current_setting('test.lock_exp_back'), 'SF019', 'a back dated cash expense inside the counted days is refused');
select is(current_setting('test.mpesa_exp'), 'ok', 'an M-Pesa expense is still allowed on a counted day');
select is(current_setting('test.vq1_lock'), 'SF019', 'a cash quick sale on a counted day cannot be cancelled');
select is(current_setting('test.ve1_lock'), 'SF019', 'a cash expense on a counted day cannot be cancelled');
select is(current_setting('test.vq2_ok'), 'ok', 'an M-Pesa quick sale can be cancelled on a counted day');
select is(current_setting('test.vq2_again'), 'SF017', 'a quick sale cannot be cancelled twice');
select is(current_setting('test.o2_state'), 'awaiting_payment', 'the refused cash payment changed nothing');
select is(current_setting('test.cashord') || '/' || current_setting('test.o1_state'), 'ok/paid/cash', 'the cash payment before the lock worked');
select is(current_setting('test.s_closed')::jsonb ->> 'day_closed', 'true', 'the summary says the day is counted');

/* Cancelling a cash up */
select is(current_setting('test.vcu_att'), '42501', 'an attendant cannot cancel a cash up');
select is(current_setting('test.vcu_mgr'), '42501', 'a manager cannot cancel a cash up');
select is(current_setting('test.vcu_out'), '42501', 'the owner of another shop cannot cancel a cash up');
select is(current_setting('test.vcu_unknown'), '42501', 'an unknown cash up gives the same refusal');
select is(current_setting('test.vcu_short'), '22023', 'cancelling a cash up needs a reason');
select is(current_setting('test.vcu_ok'), 'ok', 'the owner can cancel the latest cash up');
select is(current_setting('test.vcu_again'), 'SF017', 'a cash up cannot be cancelled twice');
select is(current_setting('test.s_open')::jsonb ->> 'day_closed', 'false', 'the day is open again');
select isnt(left(current_setting('test.q5'), 3), 'ERR', 'a cash sale works again after the cash up was cancelled');
select is(current_setting('test.cu1_void'), '11111111-1111-4111-8111-111111111111/Counted too early', 'the cancelled cash up stays with who and why');
select is(current_setting('test.cu2_row'), '725000/720000/-5000/Short after change/720000', 'the second cash up stores the shortage and its note');
select is(current_setting('test.cu_totals'), '2/1', 'two cash ups exist and only one is active');

/* The float carries over */
select is((current_setting('test.prev_beta')::jsonb ->> 'first_cash_up') || '/' || (current_setting('test.prev_beta')::jsonb ->> 'opening_float_minor') || '/' || (current_setting('test.prev_beta')::jsonb ->> 'from_date') || '/' || (current_setting('test.prev_beta')::jsonb ->> 'expected_minor'), 'false/40000/' || ((now() at time zone 'Africa/Nairobi')::date - 1)::text || '/37000', 'the next cash up starts from the last float and the next day');
select is(current_setting('test.prev_beta_old'), 'SF020', 'a day that is already counted is refused');
select is(current_setting('test.cb')::jsonb ->> 'next_float_minor', '37000', 'the owner of beta can confirm with the carried over float');
select is(current_setting('test.vcu_notlatest'), '22023', 'only the latest cash up can be cancelled');

/* The summary with quick sales */
select is((current_setting('test.s_final')::jsonb #>> '{sales,orders_count}') || '/' || (current_setting('test.s_final')::jsonb #>> '{sales,cash_minor}') || '/' || (current_setting('test.s_final')::jsonb #>> '{sales,total_minor}'), '1/30000/30000', 'order sales are unchanged');
select is((current_setting('test.s_final')::jsonb #>> '{quick_sales,count}') || '/' || (current_setting('test.s_final')::jsonb #>> '{quick_sales,cash_minor}') || '/' || (current_setting('test.s_final')::jsonb #>> '{quick_sales,mpesa_minor}') || '/' || (current_setting('test.s_final')::jsonb #>> '{quick_sales,total_minor}') || '/' || (current_setting('test.s_final')::jsonb #>> '{quick_sales,discount_minor}'), '4/600000/50000/650000/0', 'quick sales add up and the cancelled one is left out');
select is((current_setting('test.s_final')::jsonb #>> '{expenses,total_minor}') || '/' || (current_setting('test.s_final')::jsonb #>> '{expenses,cash_minor}') || '/' || (current_setting('test.s_final')::jsonb #>> '{expenses,mpesa_minor}'), '6000/5000/1000', 'expenses add up');
select is(current_setting('test.s_final')::jsonb ->> 'net_minor', '674000', 'net is orders plus quick sales minus expenses');
select is(current_setting('test.s_final')::jsonb ->> 'day_closed', 'true', 'the day is counted again');
select is(current_setting('test.s_mgr')::jsonb ->> 'net_minor', '674000', 'a manager sees the same net');
select is(current_setting('test.s_att'), '42501', 'an attendant still cannot see the summary');

select * from finish();

rollback;
