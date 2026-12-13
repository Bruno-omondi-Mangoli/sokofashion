/*
  Chunk 38: tests that try to break the M-Pesa part of closing counts (D102).
  Shops: alpha (1111 owner, 3333 attendant), beta (4444 owner).
  Alpha orders: O1 paid M-Pesa today 20000, O2 paid M-Pesa three days ago 7000, O3 paid cash today 9000,
  O4 still waiting for payment 5000.
  Alpha quick sales: Q1 M-Pesa 8000, Q2 M-Pesa 6000 cancelled, Q3 cash 4000.
  So alpha expected M-Pesa is 28000 and expected cash is 13000 (no cash up, no expenses).
  Beta has one M-Pesa order of 11000 paid today, so beta expected M-Pesa is 11000.
  Counts: c1 attendant (cash 13000, M-Pesa 27000), c2 attendant (13000, 28000), c3 owner (13000, 30000),
  then a fourth count is refused.
*/

begin;

select plan(39);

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
  ('11111111-1111-4111-8111-111111111111', 'mp-owner@example.test', now()),
  ('33333333-3333-4333-8333-333333333333', 'mp-attendant@example.test', now()),
  ('44444444-4444-4444-8444-444444444444', 'mp-beta@example.test', now());

set local session_replication_role = replica;

insert into public.shops (id, slug, name, country_code, currency_code, language, status, created_at, updated_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'alphashop', 'Alpha Shop', 'KE', 'KES', 'en', 'active', now(), now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'betashop', 'Beta Shop', 'KE', 'KES', 'en', 'active', now(), now());

insert into public.shop_members (id, shop_id, user_id, role, is_active, created_at) values
  ('99999999-9999-4999-8999-999999999991', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '11111111-1111-4111-8111-111111111111', 'owner', true, now()),
  ('99999999-9999-4999-8999-999999999993', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '33333333-3333-4333-8333-333333333333', 'attendant', true, now()),
  ('99999999-9999-4999-8999-999999999994', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', '44444444-4444-4444-8444-444444444444', 'owner', true, now());

insert into public.orders (id, shop_id, reference, status, buyer_name, buyer_phone, delivery_method, delivery_note, currency_code, subtotal_minor, delivery_fee_minor, total_minor, expires_at, paid_method, paid_at) values
  ('ffffffff-ffff-4fff-8fff-fffffffffff1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFMP2345', 'paid', 'Buyer One', '254711111101', 'pickup', null, 'KES', 20000, 0, 20000, now() + interval '5 hours', 'mpesa', now()),
  ('ffffffff-ffff-4fff-8fff-fffffffffff2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFMP3456', 'paid', 'Buyer Two', '254711111102', 'pickup', null, 'KES', 7000, 0, 7000, now() + interval '5 hours', 'mpesa', now() - interval '3 days'),
  ('ffffffff-ffff-4fff-8fff-fffffffffff3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFMP4567', 'paid', 'Buyer Three', '254711111103', 'pickup', null, 'KES', 9000, 0, 9000, now() + interval '5 hours', 'cash', now()),
  ('ffffffff-ffff-4fff-8fff-fffffffffff4', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SFMP5678', 'awaiting_payment', 'Buyer Four', '254711111104', 'pickup', null, 'KES', 5000, 0, 5000, now() + interval '5 hours', null, null),
  ('ffffffff-ffff-4fff-8fff-fffffffffff5', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'SFMP6789', 'paid', 'Buyer Five', '254711111105', 'pickup', null, 'KES', 11000, 0, 11000, now() + interval '5 hours', 'mpesa', now());

insert into public.quick_sales (shop_id, sale_date, method, list_total_minor, received_minor, created_by, voided_at, voided_by, void_reason) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', (now() at time zone 'Africa/Nairobi')::date, 'mpesa', 8000, 8000, '11111111-1111-4111-8111-111111111111', null, null, null),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', (now() at time zone 'Africa/Nairobi')::date, 'mpesa', 6000, 6000, '11111111-1111-4111-8111-111111111111', now(), '11111111-1111-4111-8111-111111111111', 'Wrong sale'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', (now() at time zone 'Africa/Nairobi')::date, 'cash', 4000, 4000, '11111111-1111-4111-8111-111111111111', null, null, null);

set local session_replication_role = origin;

set local role authenticated;

do $body$
declare
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  a2 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2';
  d0 date := (now() at time zone 'Africa/Nairobi')::date;
begin
  /* The attendant breaks the M-Pesa rules, then counts twice */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.cnt('r_mnull', a1, 13000, null::bigint, '[]'::jsonb, null);
  perform tests.cnt('r_mneg', a1, 13000, -1, '[]'::jsonb, null);
  perform tests.cnt('r_mbig', a1, 13000, 100000000001, '[]'::jsonb, null);
  perform tests.cnt('c1', a1, 13000, 27000, '[]'::jsonb, null);
  perform tests.cnt('c2', a1, 13000, 28000, '[]'::jsonb, null);
  perform tests.grab('n_att_exp', 'select count(*)::text from public.closing_counts where expected_mpesa_minor is not null');
  perform tests.run('rep_att', format($$select public.get_closing_count_report(%L::uuid, %L::date)$$, a1, d0));

  /* The owner counts too, a third count */
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.cnt('c3', a1, 13000, 30000, '[]'::jsonb, null);

  /* The attendant again: a fourth count today is refused */
  perform tests.act('33333333-3333-4333-8333-333333333333');
  perform tests.cnt('c_limit', a1, 13000, 28000, '[]'::jsonb, null);

  /* The owner of beta: an outsider to alpha, and a count in beta */
  perform tests.act('44444444-4444-4444-8444-444444444444');
  perform tests.cnt('c_out', a1, 0, 28000, '[]'::jsonb, null);
  perform tests.run('rep_out', format($$select public.get_closing_count_report(%L::uuid, %L::date)$$, a1, d0));
  perform tests.grab('n_beta_reads_alpha', format($$select count(*)::text from public.closing_counts where shop_id = %L::uuid$$, a1));
  perform tests.cnt('cb', a2, 0, 11000, '[]'::jsonb, null);

  /* No session */
  perform tests.act('');
  perform tests.cnt('c_none', a1, 0, 28000, '[]'::jsonb, null);
end;
$body$;

reset role;

/* Make the first count two hours old, because every row made in one test shares one clock */
update public.closing_counts set created_at = now() - interval '2 hours' where id = current_setting('test.c1')::uuid;

/* As the database owner: try to break the table rules, then store an old style count */
do $body$
declare
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  d0 date := (now() at time zone 'Africa/Nairobi')::date;
begin
  perform tests.run('k_one', format($$insert into public.closing_counts (shop_id, count_date, counted_cash_minor, expected_cash_minor, cash_difference_minor, float_known, counted_mpesa_minor) values (%L::uuid, %L::date, 0, 0, 0, false, 100)$$, a1, d0));
  perform tests.run('k_diff', format($$insert into public.closing_counts (shop_id, count_date, counted_cash_minor, expected_cash_minor, cash_difference_minor, float_known, counted_mpesa_minor, expected_mpesa_minor, mpesa_difference_minor) values (%L::uuid, %L::date, 0, 0, 0, false, 100, 50, 10)$$, a1, d0));
  perform tests.run('k_neg', format($$insert into public.closing_counts (shop_id, count_date, counted_cash_minor, expected_cash_minor, cash_difference_minor, float_known, counted_mpesa_minor, expected_mpesa_minor, mpesa_difference_minor) values (%L::uuid, %L::date, 0, 0, 0, false, -5, 0, -5)$$, a1, d0));
  perform tests.run('k_old', format($$insert into public.closing_counts (shop_id, count_date, counted_cash_minor, expected_cash_minor, cash_difference_minor, float_known) values (%L::uuid, %L::date, 0, 0, 0, false)$$, a1, d0 - 30));

  perform set_config('test.c1_m', (select c.counted_mpesa_minor || '/' || c.expected_mpesa_minor || '/' || c.mpesa_difference_minor from public.closing_counts c where c.id = current_setting('test.c1')::uuid), true);
  perform set_config('test.c2_m', (select c.counted_mpesa_minor || '/' || c.expected_mpesa_minor || '/' || c.mpesa_difference_minor from public.closing_counts c where c.id = current_setting('test.c2')::uuid), true);
  perform set_config('test.c3_m', (select c.counted_mpesa_minor || '/' || c.expected_mpesa_minor || '/' || c.mpesa_difference_minor from public.closing_counts c where c.id = current_setting('test.c3')::uuid), true);
  perform set_config('test.cb_m', (select c.counted_mpesa_minor || '/' || c.expected_mpesa_minor || '/' || c.mpesa_difference_minor from public.closing_counts c where c.id = current_setting('test.cb')::uuid), true);
  perform set_config('test.c1_cash', (select c.counted_cash_minor || '/' || c.expected_cash_minor || '/' || c.cash_difference_minor || '/' || c.float_known::text from public.closing_counts c where c.id = current_setting('test.c1')::uuid), true);
end;
$body$;

set local role authenticated;

do $body$
declare
  a1 constant uuid := 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  d0 date := (now() at time zone 'Africa/Nairobi')::date;
begin
  perform tests.act('11111111-1111-4111-8111-111111111111');
  perform tests.grab('rep', format($$select public.get_closing_count_report(%L::uuid, %L::date)::text$$, a1, d0));
  perform tests.grab('rep_old', format($$select public.get_closing_count_report(%L::uuid, %L::date)::text$$, a1, d0 - 30));
end;
$body$;

reset role;

/* Fixture proof */
select is((select count(*)::int from public.orders where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 4, 'fixture: alpha has four orders');
select is((select count(*)::int from public.quick_sales where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 3, 'fixture: alpha has three quick sales');
select is((select count(*)::int from public.orders where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2' and paid_method = 'mpesa'), 1, 'fixture: beta has its own M-Pesa order');
select is((select count(*)::int from public.quick_sales where shop_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1' and voided_at is not null), 1, 'fixture: one quick sale is cancelled');

/* The function itself */
select is(to_regprocedure('public.submit_closing_count(uuid, bigint, jsonb, text)') is null, true, 'the old four argument function is gone');
select is(has_function_privilege('anon', 'public.submit_closing_count(uuid, bigint, bigint, jsonb, text)', 'execute'), false, 'anon cannot submit a closing count');
select is(has_function_privilege('authenticated', 'public.submit_closing_count(uuid, bigint, bigint, jsonb, text)', 'execute'), true, 'authenticated can run the new submit_closing_count');
select is((select p.prorettype::regtype::text from pg_proc p where p.oid = 'public.submit_closing_count(uuid, bigint, bigint, jsonb, text)'::regprocedure), 'uuid', 'submit returns only an id, never the expected figures');
select ok((select p.prosecdef and p.proconfig::text like '%search_path%' from pg_proc p where p.oid = 'public.submit_closing_count(uuid, bigint, bigint, jsonb, text)'::regprocedure), 'submit is security definer with a fixed search_path');

/* Breaking the M-Pesa input rules */
select is(current_setting('test.r_mnull'), 'ERR 22023', 'a missing M-Pesa amount is refused');
select is(current_setting('test.r_mneg'), 'ERR 22023', 'a negative M-Pesa amount is refused');
select is(current_setting('test.r_mbig'), 'ERR 22023', 'an M-Pesa amount above the maximum is refused');

/* Counting and the daily limit */
select isnt(left(current_setting('test.c1'), 3), 'ERR', 'an attendant can save a count with M-Pesa');
select isnt(left(current_setting('test.c2'), 3), 'ERR', 'an attendant can count again');
select isnt(left(current_setting('test.c3'), 3), 'ERR', 'the owner can save a count with M-Pesa');
select is(current_setting('test.c_limit'), 'ERR SF021', 'a fourth count in one day is still refused');

/* Outsiders */
select is(current_setting('test.c_out'), 'ERR 42501', 'the owner of another shop cannot save a count');
select is(current_setting('test.c_none'), 'ERR 42501', 'a caller with no session cannot save a count');

/* What was stored */
select is(current_setting('test.c1_m'), '27000/28000/-1000', 'the expected M-Pesa counts only live M-Pesa from today in this shop');
select is(current_setting('test.c2_m'), '28000/28000/0', 'an exact M-Pesa count has no difference');
select is(current_setting('test.c3_m'), '30000/28000/2000', 'more M-Pesa than recorded shows as a positive difference');
select is(current_setting('test.cb_m'), '11000/11000/0', 'beta expected M-Pesa never includes alpha sales');
select is(current_setting('test.c1_cash'), '13000/13000/0/false', 'the cash part still works the same');

/* Only the owner reads */
select is(current_setting('test.n_att_exp'), '0', 'an attendant reads no expected M-Pesa figure');
select is(current_setting('test.rep_att'), '42501', 'an attendant cannot read the report');
select is(current_setting('test.rep_out'), '42501', 'the owner of another shop cannot read the report');
select is(current_setting('test.n_beta_reads_alpha'), '0', 'the owner of another shop reads no counts of alpha');

/* Table rules, tried as the database owner */
select is(current_setting('test.k_one'), '23514', 'a counted M-Pesa amount without the other two is refused by the table');
select is(current_setting('test.k_diff'), '23514', 'a wrong M-Pesa difference is refused by the table');
select is(current_setting('test.k_neg'), '23514', 'a negative counted M-Pesa amount is refused by the table');
select is(current_setting('test.k_old'), 'ok', 'a count with no M-Pesa figures is still allowed, like the old counts');

/* The owner report */
select is(jsonb_array_length(current_setting('test.rep')::jsonb), 3, 'the report holds the three counts of alpha');
select is((select e ->> 'expected_mpesa_minor' from jsonb_array_elements(current_setting('test.rep')::jsonb) e where e ->> 'counted_mpesa_minor' = '27000'), '28000', 'the report shows the frozen expected M-Pesa');
select is((select e ->> 'mpesa_difference_minor' from jsonb_array_elements(current_setting('test.rep')::jsonb) e where e ->> 'counted_mpesa_minor' = '27000'), '-1000', 'the report shows the M-Pesa difference');
select is((select e ->> 'mpesa_after_minor' from jsonb_array_elements(current_setting('test.rep')::jsonb) e where e ->> 'counted_mpesa_minor' = '27000'), '28000', 'M-Pesa recorded after the first count is shown');
select is((select e ->> 'mpesa_after_minor' from jsonb_array_elements(current_setting('test.rep')::jsonb) e where e ->> 'counted_mpesa_minor' = '28000'), '0', 'nothing was recorded after the second count');
select is((select e ->> 'mpesa_difference_minor' from jsonb_array_elements(current_setting('test.rep')::jsonb) e where e ->> 'counted_mpesa_minor' = '30000'), '2000', 'the report shows the owner count difference');
select is((select jsonb_typeof(e -> 'counted_mpesa_minor') from jsonb_array_elements(current_setting('test.rep_old')::jsonb) e limit 1), 'null', 'an old count shows M-Pesa as not counted');
select is((select jsonb_typeof(e -> 'mpesa_after_minor') from jsonb_array_elements(current_setting('test.rep_old')::jsonb) e limit 1), 'null', 'an old count has no M-Pesa recorded after figure');

select * from finish();

rollback;
