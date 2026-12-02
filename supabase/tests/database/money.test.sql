/*
  Chunk 35: tests that try to break cash payments, expenses and the daily summary.
  Shops: alpha (1111 owner, 2222 manager, 3333 attendant), beta (4444 owner).
  Beta already holds 200 expenses created now, so one more must be refused.
  Alpha orders: O1 150000 (unpaid, paid in cash by the attendant), O2 90000 (unpaid with a waiting
  M-Pesa code, paid in cash by the owner), O3 50000 (paid by M-Pesa today), O4 30000 (completed,
  cash today), O5 70000 (paid by M-Pesa two days ago), O6 40000 (stays unpaid), O8 (cancelled),
  O9 25000 (waiting M-Pesa code, confirmed by the manager). Beta order: O7.
  Expected today for alpha: sales 345000 (M-Pesa 75000, cash 270000) from five orders.
  Expenses today seen by the owner: 55000 (transport 5000 cash, staff pay 20000 M-Pesa,
  stock purchase 30000 cash). The manager sees 35000, because staff pay is hidden.
*/

begin;

select plan(89);

set local session_replication_role = replica;

insert into public.shops (id, slug, name, country_code, currency_code, language, status, created_at, updated_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'alphashop', 'Alpha Shop', 'KE', 'KES', 'en', 'active', now(), now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'betashop', 'Beta Shop', 'KE', 'KES', 'en', 'active', now(), now());

insert into public.shop_members (id, shop_id, user_id, role, is_active, created_at) values
  ('99999999-9999-4999-8999-999999999991', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '11111111-1111-4111-8111-111111111111', 'owner', true, now()),
  ('99999999-9999-4999-8999-999999999992', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '22222222-2222-4222-8222-222222222222', 'manager', true, now()),
  ('99999999-9999-4999-8999-999999999993', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '33333333-3333-4333-8333-333333333333', 'attendant', true, now()),
  ('99999999-9999-4999-8999-999999999994', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', '44444444-4444-4444-8444-444444444444', 'owner', true, now());

insert into public.orders (id, shop_id, reference, status, buyer_name, buyer_phone, delivery_method, delivery_note, currency_code, subtotal_minor, delivery_fee_minor, total_minor, expires_at, paid_method, paid_at, completed_at) values
  ('ffffffff-ffff-4fff-8fff-fffffffffff1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-ABC234', 'awaiting_payment', 'Buyer One', '254711111101', 'pickup', null, 'KES', 150000, 0, 150000, now() + interval '5 hours', null, null, null),
  ('ffffffff-ffff-4fff-8fff-fffffffffff2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-BCD234', 'awaiting_payment', 'Buyer Two', '254711111102', 'pickup', null, 'KES', 90000, 0, 90000, now() + interval '5 hours', null, null, null),
  ('ffffffff-ffff-4fff-8fff-fffffffffff3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-CDE234', 'paid', 'Buyer Three', '254711111103', 'pickup', null, 'KES', 50000, 0, 50000, now() + interval '5 hours', 'mpesa', now(), null),
  ('ffffffff-ffff-4fff-8fff-fffffffffff4', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-DEF234', 'completed', 'Buyer Four', '254711111104', 'pickup', null, 'KES', 30000, 0, 30000, now() + interval '5 hours', 'cash', now(), now()),
  ('ffffffff-ffff-4fff-8fff-fffffffffff5', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-EFG234', 'paid', 'Buyer Five', '254711111105', 'pickup', null, 'KES', 70000, 0, 70000, now() + interval '5 hours', 'mpesa', now() - interval '2 days', null),
  ('ffffffff-ffff-4fff-8fff-fffffffffff6', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-FGH234', 'awaiting_payment', 'Buyer Six', '254711111106', 'pickup', null, 'KES', 40000, 0, 40000, now() + interval '5 hours', null, null, null),
  ('ffffffff-ffff-4fff-8fff-fffffffffff7', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'SF-GHJ234', 'awaiting_payment', 'Buyer Seven', '254711111107', 'pickup', null, 'KES', 20000, 0, 20000, now() + interval '5 hours', null, null, null),
  ('ffffffff-ffff-4fff-8fff-fffffffffff8', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-HJK234', 'cancelled', 'Buyer Eight', '254711111108', 'pickup', null, 'KES', 10000, 0, 10000, now() + interval '5 hours', null, null, null),
  ('ffffffff-ffff-4fff-8fff-fffffffffff9', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-JKM234', 'awaiting_payment', 'Buyer Nine', '254711111109', 'pickup', null, 'KES', 25000, 0, 25000, now() + interval '5 hours', null, null, null);

insert into public.payments (id, order_id, shop_id, mpesa_code, status, amount_minor, submitted_at, decided_at) values
  ('55555555-5555-4555-8555-555555555552', 'ffffffff-ffff-4fff-8fff-fffffffffff2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'FIXTURE002', 'pending', null, now(), null),
  ('55555555-5555-4555-8555-555555555559', 'ffffffff-ffff-4fff-8fff-fffffffffff9', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'FIXTURE009', 'pending', null, now(), null);

insert into public.expenses (shop_id, category, amount_minor, spent_on, paid_from, note, created_at)
select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2'::uuid, 'other'::public.expense_category, 100, (now() at time zone 'Africa/Nairobi')::date, 'mpesa'::public.expense_source, 'fixture', now()
from generate_series(1, 200);

set local session_replication_role = origin;

set local role authenticated;

do $$
declare
  d0 date := (now() at time zone 'Africa/Nairobi')::date;
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  a2 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2';
begin
  /* The attendant: cannot add expenses or see the summary, but takes cash and breaks the cash rules */
  perform set_config('request.jwt.claims', '{"sub":"33333333-3333-4333-8333-333333333333","role":"authenticated"}', true);
  begin
    perform public.add_expense(a1, 'transport', 5000, d0, 'cash', 'Matatu');
    perform set_config('test.x_att', 'ok', true);
  exception when others then
    perform set_config('test.x_att', sqlstate, true);
  end;
  begin
    perform public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff1', 150000);
    perform set_config('test.p_att', 'ok', true);
  exception when others then
    perform set_config('test.p_att', sqlstate, true);
  end;
  begin
    perform public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff6', 39999);
    perform set_config('test.p_wrong', 'ok', true);
  exception when others then
    perform set_config('test.p_wrong', sqlstate, true);
  end;
  begin
    perform public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff6', null::bigint);
    perform set_config('test.p_null', 'ok', true);
  exception when others then
    perform set_config('test.p_null', sqlstate, true);
  end;
  begin
    perform public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff8', 10000);
    perform set_config('test.p_cancelled', 'ok', true);
  exception when others then
    perform set_config('test.p_cancelled', sqlstate, true);
  end;
  begin
    perform public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff1', 150000);
    perform set_config('test.p_again', 'ok', true);
  exception when others then
    perform set_config('test.p_again', sqlstate, true);
  end;
  begin
    perform public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff5', 70000);
    perform set_config('test.p_paidorder', 'ok', true);
  exception when others then
    perform set_config('test.p_paidorder', sqlstate, true);
  end;
  begin
    perform public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-ffffffffff99', 100);
    perform set_config('test.p_unknown', 'ok', true);
  exception when others then
    perform set_config('test.p_unknown', sqlstate, true);
  end;
  begin
    perform public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff7', 20000);
    perform set_config('test.p_cross', 'ok', true);
  exception when others then
    perform set_config('test.p_cross', sqlstate, true);
  end;
  begin
    perform public.get_daily_summary(a1, d0);
    perform set_config('test.s_att', 'ok', true);
  exception when others then
    perform set_config('test.s_att', sqlstate, true);
  end;

  /* The manager: adds a normal expense, cannot add staff pay, confirms an M-Pesa code, cannot cancel an expense */
  perform set_config('request.jwt.claims', '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}', true);
  begin
    perform set_config('test.e1', public.add_expense(a1, 'transport', 5000, d0, 'cash', 'Matatu')::text, true);
  exception when others then
    perform set_config('test.e1', 'ERR ' || sqlstate, true);
  end;
  begin
    perform public.add_expense(a1, 'staff_pay', 20000, d0, 'mpesa', null);
    perform set_config('test.x_mgr_staff', 'ok', true);
  exception when others then
    perform set_config('test.x_mgr_staff', sqlstate, true);
  end;
  begin
    perform public.confirm_payment('55555555-5555-4555-8555-555555555559', 25000);
    perform set_config('test.cf_ok', 'ok', true);
  exception when others then
    perform set_config('test.cf_ok', sqlstate, true);
  end;
  begin
    perform public.void_expense(current_setting('test.e1')::uuid, 'Entered by mistake');
    perform set_config('test.v_mgr', 'ok', true);
  exception when others then
    perform set_config('test.v_mgr', sqlstate, true);
  end;

  /* The owner: adds every kind of expense, breaks the expense rules, cancels one, takes cash, reads summaries */
  perform set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
  begin
    perform set_config('test.e2', public.add_expense(a1, 'staff_pay', 20000, d0, 'mpesa', null)::text, true);
  exception when others then
    perform set_config('test.e2', 'ERR ' || sqlstate, true);
  end;
  begin
    perform set_config('test.e3', public.add_expense(a1, 'rent', 100000, d0 - 1, 'mpesa', null)::text, true);
  exception when others then
    perform set_config('test.e3', 'ERR ' || sqlstate, true);
  end;
  begin
    perform set_config('test.e4', public.add_expense(a1, 'airtime', 1000, d0, 'cash', null)::text, true);
  exception when others then
    perform set_config('test.e4', 'ERR ' || sqlstate, true);
  end;
  begin
    perform set_config('test.e5', public.add_expense(a1, 'stock_purchase', 30000, d0, 'cash', '  Fabric  ')::text, true);
  exception when others then
    perform set_config('test.e5', 'ERR ' || sqlstate, true);
  end;
  begin
    perform set_config('test.e6', public.add_expense(a1, 'transport', 700, d0 - 7, 'cash', null)::text, true);
  exception when others then
    perform set_config('test.e6', 'ERR ' || sqlstate, true);
  end;
  begin
    perform public.add_expense(a1, 'transport', 0, d0, 'cash', null);
    perform set_config('test.x_zero', 'ok', true);
  exception when others then
    perform set_config('test.x_zero', sqlstate, true);
  end;
  begin
    perform public.add_expense(a1, 'transport', 100000001, d0, 'cash', null);
    perform set_config('test.x_big', 'ok', true);
  exception when others then
    perform set_config('test.x_big', sqlstate, true);
  end;
  begin
    perform public.add_expense(a1, 'transport', 500, d0 + 1, 'cash', null);
    perform set_config('test.x_future', 'ok', true);
  exception when others then
    perform set_config('test.x_future', sqlstate, true);
  end;
  begin
    perform public.add_expense(a1, 'transport', 500, d0 - 8, 'cash', null);
    perform set_config('test.x_old', 'ok', true);
  exception when others then
    perform set_config('test.x_old', sqlstate, true);
  end;
  begin
    perform public.add_expense(a1, 'other', 500, d0, 'cash', null);
    perform set_config('test.x_other_nonote', 'ok', true);
  exception when others then
    perform set_config('test.x_other_nonote', sqlstate, true);
  end;
  begin
    perform public.add_expense(a1, 'transport', 500, d0, 'cash', repeat('x', 201));
    perform set_config('test.x_longnote', 'ok', true);
  exception when others then
    perform set_config('test.x_longnote', sqlstate, true);
  end;
  begin
    perform public.add_expense('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa9', 'transport', 500, d0, 'cash', null);
    perform set_config('test.x_unknown', 'ok', true);
  exception when others then
    perform set_config('test.x_unknown', sqlstate, true);
  end;

  begin
    perform public.void_expense(current_setting('test.e4')::uuid, 'x');
    perform set_config('test.v_short', 'ok', true);
  exception when others then
    perform set_config('test.v_short', sqlstate, true);
  end;
  begin
    perform public.void_expense('55555555-5555-4555-8555-5555555555ff', 'Entered by mistake');
    perform set_config('test.v_unknown', 'ok', true);
  exception when others then
    perform set_config('test.v_unknown', sqlstate, true);
  end;
  begin
    perform public.void_expense(current_setting('test.e4')::uuid, 'Entered by mistake');
    perform set_config('test.v_ok', 'ok', true);
  exception when others then
    perform set_config('test.v_ok', sqlstate, true);
  end;
  begin
    perform public.void_expense(current_setting('test.e4')::uuid, 'Entered by mistake');
    perform set_config('test.v_again', 'ok', true);
  exception when others then
    perform set_config('test.v_again', sqlstate, true);
  end;

  begin
    perform public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff2', 90000);
    perform set_config('test.p_owner', 'ok', true);
  exception when others then
    perform set_config('test.p_owner', sqlstate, true);
  end;

  perform set_config('test.s_owner', public.get_daily_summary(a1, d0)::text, true);
  perform set_config('test.s_yday', public.get_daily_summary(a1, d0 - 1)::text, true);
  perform set_config('test.s_2d', public.get_daily_summary(a1, d0 - 2)::text, true);
  begin
    perform public.get_daily_summary(a1, d0 + 1);
    perform set_config('test.s_future', 'ok', true);
  exception when others then
    perform set_config('test.s_future', sqlstate, true);
  end;
  begin
    perform public.get_daily_summary(a1, null::date);
    perform set_config('test.s_nulldate', 'ok', true);
  exception when others then
    perform set_config('test.s_nulldate', sqlstate, true);
  end;
  begin
    perform public.get_daily_summary(a1, d0 - 401);
    perform set_config('test.s_old', 'ok', true);
  exception when others then
    perform set_config('test.s_old', sqlstate, true);
  end;
  perform set_config('test.n_owner', (select count(*) from public.expenses e where e.shop_id = a1)::text, true);

  /* The manager again: reads the summary and the rows after everything happened */
  perform set_config('request.jwt.claims', '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}', true);
  perform set_config('test.s_mgr', public.get_daily_summary(a1, d0)::text, true);
  perform set_config('test.n_mgr', (select count(*) from public.expenses e where e.shop_id = a1)::text, true);

  /* The attendant again: sees no expense rows */
  perform set_config('request.jwt.claims', '{"sub":"33333333-3333-4333-8333-333333333333","role":"authenticated"}', true);
  perform set_config('test.n_att', (select count(*) from public.expenses e where e.shop_id = a1)::text, true);

  /* The owner of beta: an outsider to alpha, and the shop that is already full of expenses */
  perform set_config('request.jwt.claims', '{"sub":"44444444-4444-4444-8444-444444444444","role":"authenticated"}', true);
  begin
    perform public.add_expense(a1, 'transport', 500, d0, 'cash', null);
    perform set_config('test.x_out', 'ok', true);
  exception when others then
    perform set_config('test.x_out', sqlstate, true);
  end;
  begin
    perform public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff6', 40000);
    perform set_config('test.p_out', 'ok', true);
  exception when others then
    perform set_config('test.p_out', sqlstate, true);
  end;
  begin
    perform public.void_expense(current_setting('test.e1')::uuid, 'Not mine to cancel');
    perform set_config('test.v_out', 'ok', true);
  exception when others then
    perform set_config('test.v_out', sqlstate, true);
  end;
  begin
    perform public.get_daily_summary(a1, d0);
    perform set_config('test.s_out', 'ok', true);
  exception when others then
    perform set_config('test.s_out', sqlstate, true);
  end;
  begin
    perform public.add_expense(a2, 'transport', 100, d0, 'cash', 'One too many');
    perform set_config('test.x_limit', 'ok', true);
  exception when others then
    perform set_config('test.x_limit', sqlstate, true);
  end;
  perform set_config('test.n_out', (select count(*) from public.expenses e where e.shop_id = a1)::text, true);
  perform set_config('test.n_beta_own', (select count(*) from public.expenses e where e.shop_id = a2)::text, true);

  /* No session at all */
  perform set_config('request.jwt.claims', '', true);
  begin
    perform public.add_expense(a1, 'transport', 500, d0, 'cash', null);
    perform set_config('test.x_none', 'ok', true);
  exception when others then
    perform set_config('test.x_none', sqlstate, true);
  end;
  begin
    perform public.mark_order_paid_cash('ffffffff-ffff-4fff-8fff-fffffffffff6', 40000);
    perform set_config('test.p_none', 'ok', true);
  exception when others then
    perform set_config('test.p_none', sqlstate, true);
  end;
  begin
    perform public.void_expense(current_setting('test.e1')::uuid, 'No session here');
    perform set_config('test.v_none', 'ok', true);
  exception when others then
    perform set_config('test.v_none', sqlstate, true);
  end;
  begin
    perform public.get_daily_summary(a1, d0);
    perform set_config('test.s_none', 'ok', true);
  exception when others then
    perform set_config('test.s_none', sqlstate, true);
  end;
  /* An unknown shop for the summary, asked by the owner of alpha */
  perform set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
  begin
    perform public.get_daily_summary('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa9', d0);
    perform set_config('test.s_unknown', 'ok', true);
  exception when others then
    perform set_config('test.s_unknown', sqlstate, true);
  end;

  perform set_config('request.jwt.claims', '', true);
  perform set_config('test.n_none', (select count(*) from public.expenses e where e.shop_id = a1)::text, true);
end;
$$;

reset role;

do $$
begin
  perform set_config('test.o1_state', (select o.status::text || '/' || o.paid_method::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff1'), true);
  perform set_config('test.o1_by', (select o.paid_by::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff1'), true);
  perform set_config('test.o6_after', (select o.status::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff6'), true);
  perform set_config('test.o2_pay', (select p.status::text from public.payments p where p.id = '55555555-5555-4555-8555-555555555552'), true);
  perform set_config('test.o2_state', (select o.status::text || '/' || o.paid_method::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff2'), true);
  perform set_config('test.o9_state', (select o.status::text || '/' || o.paid_method::text || '/' || (o.paid_at is not null)::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff9'), true);
  perform set_config('test.o9_by', (select o.paid_by::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff9'), true);
  perform set_config('test.e5_note', (select e.note from public.expenses e where e.id = current_setting('test.e5')::uuid), true);
  perform set_config('test.e4_stored', (select e.voided_by::text || '/' || e.void_reason from public.expenses e where e.id = current_setting('test.e4')::uuid), true);
end;
$$;

/* Fixture proof */
select is((select count(*)::int from public.orders where shop_id in ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2')), 9, 'fixture: nine orders exist');
select is((select count(*)::int from public.expenses where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2' and note = 'fixture'), 200, 'fixture: beta holds 200 expenses');

/* Permissions */
select ok(to_regprocedure('public.add_expense(uuid, public.expense_category, bigint, date, public.expense_source, text)') is not null, 'add_expense exists');
select has_function('public', 'void_expense', array['uuid', 'text'], 'void_expense exists');
select has_function('public', 'mark_order_paid_cash', array['uuid', 'bigint'], 'mark_order_paid_cash exists');
select has_function('public', 'get_daily_summary', array['uuid', 'date'], 'get_daily_summary exists');
select is(has_function_privilege('anon', 'public.add_expense(uuid, public.expense_category, bigint, date, public.expense_source, text)', 'execute'), false, 'anon cannot add an expense');
select is(has_function_privilege('anon', 'public.void_expense(uuid, text)', 'execute'), false, 'anon cannot cancel an expense');
select is(has_function_privilege('anon', 'public.mark_order_paid_cash(uuid, bigint)', 'execute'), false, 'anon cannot mark an order paid in cash');
select is(has_function_privilege('anon', 'public.get_daily_summary(uuid, date)', 'execute'), false, 'anon cannot read the daily summary');
select is(has_function_privilege('authenticated', 'public.add_expense(uuid, public.expense_category, bigint, date, public.expense_source, text)', 'execute'), true, 'authenticated can run add_expense');
select is(has_function_privilege('authenticated', 'public.get_daily_summary(uuid, date)', 'execute'), true, 'authenticated can run get_daily_summary');
select is(has_table_privilege('anon', 'public.expenses', 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE'), false, 'anon has no permission on expenses');
select is(has_table_privilege('authenticated', 'public.expenses', 'INSERT,UPDATE,DELETE,TRUNCATE'), false, 'authenticated cannot write expenses directly');
select is(has_table_privilege('authenticated', 'public.expenses', 'SELECT'), true, 'authenticated can read expenses through row security');
select is((select relrowsecurity from pg_class where oid = 'public.expenses'::regclass), true, 'row security is on for expenses');

/* Cash payments */
select is(current_setting('test.p_att'), 'ok', 'an attendant can mark an order paid in cash');
select is(current_setting('test.o1_state'), 'paid/cash', 'the order is paid and the method is cash');
select is(current_setting('test.o1_by'), '33333333-3333-4333-8333-333333333333', 'who took the cash is recorded');
select is(current_setting('test.p_wrong'), 'SF009', 'an amount that does not match the total is refused');
select is(current_setting('test.o6_after'), 'awaiting_payment', 'a wrong amount changes nothing');
select is(current_setting('test.p_null'), '22023', 'cash without an amount is refused');
select is(current_setting('test.p_cancelled'), 'SF008', 'a cancelled order cannot be paid');
select is(current_setting('test.p_again'), 'SF008', 'a paid order cannot be paid again');
select is(current_setting('test.p_paidorder'), 'SF008', 'an order that was paid by M-Pesa cannot take cash');
select is(current_setting('test.p_unknown'), '42501', 'an unknown order gives the same refusal');
select is(current_setting('test.p_cross'), '42501', 'a team member cannot take cash for another shop');
select is(current_setting('test.p_out'), '42501', 'the owner of another shop cannot take cash');
select is(current_setting('test.p_none'), '42501', 'a caller with no session cannot take cash');
select is(current_setting('test.p_owner'), 'ok', 'the owner can take cash for an order with a waiting code');
select is(current_setting('test.o2_pay'), 'rejected', 'the waiting M-Pesa code is closed');
select is(current_setting('test.o2_state'), 'paid/cash', 'that order is paid in cash');
select is(current_setting('test.cf_ok'), 'ok', 'a manager can confirm an M-Pesa code');
select is(current_setting('test.o9_state'), 'paid/mpesa/true', 'M-Pesa confirmation records the method and the time');
select is(current_setting('test.o9_by'), '22222222-2222-4222-8222-222222222222', 'who confirmed the M-Pesa payment is recorded');

/* Adding expenses */
select is(current_setting('test.x_att'), '42501', 'an attendant cannot add an expense');
select is(current_setting('test.x_mgr_staff'), '42501', 'a manager cannot record staff pay');
select is(current_setting('test.x_out'), '42501', 'the owner of another shop cannot add an expense');
select is(current_setting('test.x_unknown'), '42501', 'an unknown shop gives the same refusal');
select is(current_setting('test.x_none'), '42501', 'a caller with no session cannot add an expense');
select isnt(left(current_setting('test.e1'), 3), 'ERR', 'a manager can add a normal expense');
select isnt(left(current_setting('test.e2'), 3), 'ERR', 'the owner can record staff pay');
select isnt(left(current_setting('test.e6'), 3), 'ERR', 'an expense 7 days back is allowed');
select is(current_setting('test.x_zero'), '22023', 'a zero amount is refused');
select is(current_setting('test.x_big'), '22023', 'an amount above the maximum is refused');
select is(current_setting('test.x_future'), '22023', 'a future date is refused');
select is(current_setting('test.x_old'), '22023', 'a date 8 days back is refused');
select is(current_setting('test.x_other_nonote'), '22023', 'an Other expense needs a note');
select is(current_setting('test.x_longnote'), '22023', 'a note above 200 characters is refused');
select is(current_setting('test.x_limit'), 'SF016', 'a shop cannot add more than 200 expenses in 24 hours');
select is(current_setting('test.e5_note'), 'Fabric', 'spaces around a note are trimmed');

/* Cancelling expenses */
select is(current_setting('test.v_mgr'), '42501', 'a manager cannot cancel an expense');
select is(current_setting('test.v_out'), '42501', 'the owner of another shop cannot cancel an expense');
select is(current_setting('test.v_unknown'), '42501', 'an unknown expense gives the same refusal');
select is(current_setting('test.v_none'), '42501', 'a caller with no session cannot cancel an expense');
select is(current_setting('test.v_short'), '22023', 'cancelling needs a reason');
select is(current_setting('test.v_ok'), 'ok', 'the owner can cancel an expense with a reason');
select is(current_setting('test.v_again'), 'SF017', 'an expense cannot be cancelled twice');
select is(current_setting('test.e4_stored'), '11111111-1111-4111-8111-111111111111/Entered by mistake', 'the cancelled row stays with who and why');

/* Who may see the summary */
select is(current_setting('test.s_att'), '42501', 'an attendant cannot see the summary');
select is(current_setting('test.s_out'), '42501', 'the owner of another shop cannot see the summary');
select is(current_setting('test.s_unknown'), '42501', 'an unknown shop gives the same refusal');
select is(current_setting('test.s_none'), '42501', 'a caller with no session cannot see the summary');
select is(current_setting('test.s_future'), '22023', 'a future date is refused');
select is(current_setting('test.s_nulldate'), '22023', 'an empty date is refused');
select is(current_setting('test.s_old'), '22023', 'a date more than 400 days back is refused');

/* The numbers */
select is(current_setting('test.s_owner')::jsonb #>> '{sales,orders_count}', '5', 'five orders were paid today');
select is(current_setting('test.s_owner')::jsonb #>> '{sales,mpesa_minor}', '75000', 'M-Pesa sales add up');
select is(current_setting('test.s_owner')::jsonb #>> '{sales,cash_minor}', '270000', 'cash sales add up');
select is(current_setting('test.s_owner')::jsonb #>> '{sales,total_minor}', '345000', 'total sales add up');
select is(current_setting('test.s_owner')::jsonb #>> '{expenses,total_minor}', '55000', 'the owner sees all of today expenses, without the cancelled one');
select is(current_setting('test.s_owner')::jsonb #>> '{expenses,cash_minor}', '35000', 'cash expenses add up');
select is(current_setting('test.s_owner')::jsonb #>> '{expenses,mpesa_minor}', '20000', 'M-Pesa expenses add up');
select is(current_setting('test.s_owner')::jsonb ->> 'net_minor', '290000', 'the owner net is sales minus expenses');
select is(current_setting('test.s_owner')::jsonb ->> 'includes_staff_pay', 'true', 'the owner summary includes staff pay');
select is(jsonb_array_length(current_setting('test.s_owner')::jsonb #> '{expenses,by_category}'), 3, 'the owner sees three expense categories');
select is(current_setting('test.s_mgr')::jsonb #>> '{expenses,total_minor}', '35000', 'a manager does not see staff pay in the total');
select is(current_setting('test.s_mgr')::jsonb ->> 'net_minor', '310000', 'the manager net leaves staff pay out');
select is(current_setting('test.s_mgr')::jsonb ->> 'includes_staff_pay', 'false', 'the manager summary says staff pay is not included');
select is(jsonb_array_length(current_setting('test.s_mgr')::jsonb #> '{expenses,by_category}'), 2, 'the manager sees two expense categories');
select is(current_setting('test.s_mgr') ~ '"category": "staff_pay"', false, 'the manager summary has no staff pay category');
select is(current_setting('test.s_yday')::jsonb ->> 'net_minor', '-100000', 'yesterday has only the rent expense');
select is((current_setting('test.s_2d')::jsonb #>> '{sales,total_minor}') || '/' || (current_setting('test.s_2d')::jsonb #>> '{sales,orders_count}'), '70000/1', 'two days ago has the old M-Pesa sale');

/* Who may read expense rows */
select is(current_setting('test.n_owner'), '6', 'the owner reads all six expense rows, including the cancelled one');
select is(current_setting('test.n_mgr'), '5', 'a manager reads the rows without staff pay');
select is(current_setting('test.n_att'), '0', 'an attendant reads no expense rows');
select is(current_setting('test.n_out'), '0', 'the owner of another shop reads none of them');
select is(current_setting('test.n_none'), '0', 'a signed in user without a session reads none of them');
select is(current_setting('test.n_beta_own'), '200', 'the owner of beta reads their own expenses');

select * from finish();

rollback;
