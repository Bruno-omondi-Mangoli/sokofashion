/*
  Chunk 34: tests that try to break set_shop_payment_instructions and mark_order_completed.
  Shops: alpha (1111 owner, 2222 manager, 3333 attendant), beta (4444 owner).
  Alpha orders: A1 ABC234 (paid), A2 BCD234 (awaiting payment), A3 CDE234 (paid).
*/

begin;

select plan(31);

set local session_replication_role = replica;

insert into public.shops (id, slug, name, country_code, currency_code, language, status, created_at, updated_at) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'alphashop', 'Alpha Shop', 'KE', 'KES', 'en', 'active', now(), now()),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', 'betashop', 'Beta Shop', 'KE', 'KES', 'en', 'active', now(), now());

insert into public.shop_members (id, shop_id, user_id, role, is_active, created_at) values
  ('99999999-9999-4999-8999-999999999991', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '11111111-1111-4111-8111-111111111111', 'owner', true, now()),
  ('99999999-9999-4999-8999-999999999992', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '22222222-2222-4222-8222-222222222222', 'manager', true, now()),
  ('99999999-9999-4999-8999-999999999993', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '33333333-3333-4333-8333-333333333333', 'attendant', true, now()),
  ('99999999-9999-4999-8999-999999999994', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2', '44444444-4444-4444-8444-444444444444', 'owner', true, now());

insert into public.orders (id, shop_id, reference, status, buyer_name, buyer_phone, delivery_method, delivery_note, currency_code, subtotal_minor, delivery_fee_minor, total_minor, expires_at) values
  ('ffffffff-ffff-4fff-8fff-fffffffffff1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-ABC234', 'paid', 'Buyer One', '254712345678', 'pickup', null, 'KES', 150000, 0, 150000, now() + interval '5 hours'),
  ('ffffffff-ffff-4fff-8fff-fffffffffff2', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-BCD234', 'awaiting_payment', 'Buyer Two', '254722222222', 'pickup', null, 'KES', 90000, 0, 90000, now() + interval '5 hours'),
  ('ffffffff-ffff-4fff-8fff-fffffffffff3', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'SF-CDE234', 'paid', 'Buyer Three', '254733333333', 'pickup', null, 'KES', 50000, 0, 50000, now() + interval '5 hours');

set local session_replication_role = origin;

/* Attendant, manager, an outsider, an unknown shop and a caller with no session try to set the instructions */
set local role authenticated;

do $$
begin
  perform set_config('request.jwt.claims', '{"sub":"33333333-3333-4333-8333-333333333333","role":"authenticated"}', true);
  begin
    perform public.set_shop_payment_instructions('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Hacked');
    perform set_config('test.i_att', 'ok', true);
  exception when others then
    perform set_config('test.i_att', sqlstate, true);
  end;

  perform set_config('request.jwt.claims', '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}', true);
  begin
    perform public.set_shop_payment_instructions('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Hacked');
    perform set_config('test.i_mgr', 'ok', true);
  exception when others then
    perform set_config('test.i_mgr', sqlstate, true);
  end;

  perform set_config('request.jwt.claims', '{"sub":"44444444-4444-4444-8444-444444444444","role":"authenticated"}', true);
  begin
    perform public.set_shop_payment_instructions('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Hacked');
    perform set_config('test.i_out', 'ok', true);
  exception when others then
    perform set_config('test.i_out', sqlstate, true);
  end;
  begin
    perform public.set_shop_payment_instructions('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa9', 'Hacked');
    perform set_config('test.i_unknown', 'ok', true);
  exception when others then
    perform set_config('test.i_unknown', sqlstate, true);
  end;

  perform set_config('request.jwt.claims', '', true);
  begin
    perform public.set_shop_payment_instructions('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Hacked');
    perform set_config('test.i_none', 'ok', true);
  exception when others then
    perform set_config('test.i_none', sqlstate, true);
  end;
end;
$$;

reset role;

do $$
begin
  perform set_config('test.after_refused', coalesce((select s.payment_instructions from public.shops s where s.id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 'NULL'), true);
end;
$$;

/* The owner saves text with spaces around it, then tries a text that is too long */
set local role authenticated;

do $$
begin
  perform set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
  begin
    perform public.set_shop_payment_instructions('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '  Till 123456  ');
    perform set_config('test.i_owner', 'ok', true);
  exception when others then
    perform set_config('test.i_owner', sqlstate, true);
  end;
  begin
    perform public.set_shop_payment_instructions('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', repeat('x', 301));
    perform set_config('test.i_long', 'ok', true);
  exception when others then
    perform set_config('test.i_long', sqlstate, true);
  end;
  perform set_config('request.jwt.claims', '', true);
end;
$$;

reset role;

do $$
begin
  perform set_config('test.stored', coalesce((select s.payment_instructions from public.shops s where s.id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 'NULL'), true);
end;
$$;

/* The buyer looks up the paid order before it is handed over */
set local role anon;

do $$
begin
  perform set_config('test.l_before', coalesce(public.lookup_order('SF-ABC234', '0712345678')::text, 'NULL'), true);
end;
$$;

reset role;

/* Hand over: the attendant does it, then tries again and tries the unpaid order. An outsider, an unknown order and no session are refused. */
set local role authenticated;

do $$
begin
  perform set_config('request.jwt.claims', '{"sub":"33333333-3333-4333-8333-333333333333","role":"authenticated"}', true);
  begin
    perform public.mark_order_completed('ffffffff-ffff-4fff-8fff-fffffffffff1');
    perform set_config('test.h_ok', 'ok', true);
  exception when others then
    perform set_config('test.h_ok', sqlstate, true);
  end;
  begin
    perform public.mark_order_completed('ffffffff-ffff-4fff-8fff-fffffffffff1');
    perform set_config('test.h_again', 'ok', true);
  exception when others then
    perform set_config('test.h_again', sqlstate, true);
  end;
  begin
    perform public.mark_order_completed('ffffffff-ffff-4fff-8fff-fffffffffff2');
    perform set_config('test.h_unpaid', 'ok', true);
  exception when others then
    perform set_config('test.h_unpaid', sqlstate, true);
  end;

  perform set_config('request.jwt.claims', '{"sub":"44444444-4444-4444-8444-444444444444","role":"authenticated"}', true);
  begin
    perform public.mark_order_completed('ffffffff-ffff-4fff-8fff-fffffffffff3');
    perform set_config('test.h_out', 'ok', true);
  exception when others then
    perform set_config('test.h_out', sqlstate, true);
  end;
  begin
    perform public.mark_order_completed('ffffffff-ffff-4fff-8fff-fffffffffff9');
    perform set_config('test.h_unknown', 'ok', true);
  exception when others then
    perform set_config('test.h_unknown', sqlstate, true);
  end;

  perform set_config('request.jwt.claims', '', true);
  begin
    perform public.mark_order_completed('ffffffff-ffff-4fff-8fff-fffffffffff3');
    perform set_config('test.h_none', 'ok', true);
  exception when others then
    perform set_config('test.h_none', sqlstate, true);
  end;
end;
$$;

reset role;

do $$
begin
  perform set_config('test.a1_status', (select o.status::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff1'), true);
  perform set_config('test.a1_by', (select o.completed_by::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff1'), true);
  perform set_config('test.a1_at', (select (o.completed_at is not null)::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff1'), true);
  perform set_config('test.a3_status', (select o.status::text from public.orders o where o.id = 'ffffffff-ffff-4fff-8fff-fffffffffff3'), true);
end;
$$;

set local role anon;

do $$
begin
  perform set_config('test.l_after', coalesce(public.lookup_order('SF-ABC234', '0712345678')::text, 'NULL'), true);
end;
$$;

reset role;

/* The owner removes the instructions with only spaces */
set local role authenticated;

do $$
begin
  perform set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
  begin
    perform public.set_shop_payment_instructions('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '   ');
    perform set_config('test.i_blank', 'ok', true);
  exception when others then
    perform set_config('test.i_blank', sqlstate, true);
  end;
  perform set_config('request.jwt.claims', '', true);
end;
$$;

reset role;

do $$
begin
  perform set_config('test.blank_val', coalesce((select s.payment_instructions from public.shops s where s.id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'), 'NULL'), true);
end;
$$;

select is((select count(*)::int from public.orders where reference in ('SF-ABC234', 'SF-BCD234', 'SF-CDE234')), 3, 'fixture: three orders exist');
select has_column('public', 'shops', 'payment_instructions', 'shops has a payment_instructions column');
select has_column('public', 'orders', 'completed_at', 'orders has a completed_at column');
select has_function('public', 'set_shop_payment_instructions', array['uuid', 'text'], 'set_shop_payment_instructions exists');
select has_function('public', 'mark_order_completed', array['uuid'], 'mark_order_completed exists');
select is(has_function_privilege('anon', 'public.set_shop_payment_instructions(uuid, text)', 'execute'), false, 'anon cannot set payment instructions');
select is(has_function_privilege('anon', 'public.mark_order_completed(uuid)', 'execute'), false, 'anon cannot mark an order handed over');
select is(has_function_privilege('authenticated', 'public.set_shop_payment_instructions(uuid, text)', 'execute'), true, 'authenticated can run set_shop_payment_instructions');
select is(has_function_privilege('authenticated', 'public.mark_order_completed(uuid)', 'execute'), true, 'authenticated can run mark_order_completed');

select is(current_setting('test.i_att'), '42501', 'an attendant cannot set the instructions');
select is(current_setting('test.i_mgr'), '42501', 'a manager cannot set the instructions');
select is(current_setting('test.i_out'), '42501', 'the owner of another shop cannot set the instructions');
select is(current_setting('test.i_unknown'), '42501', 'an unknown shop gives the same refusal');
select is(current_setting('test.i_none'), '42501', 'a caller with no session is refused');
select is(current_setting('test.after_refused'), 'NULL', 'the instructions are still empty after the refused attempts');
select is(current_setting('test.i_owner'), 'ok', 'the owner can save instructions');
select is(current_setting('test.stored'), 'Till 123456', 'spaces around the text are trimmed');
select is(current_setting('test.i_long'), '22023', 'a text above 300 characters is refused');
select is(current_setting('test.l_before')::jsonb #>> '{shop,payment_instructions}', 'Till 123456', 'the buyer lookup returns the instructions');

select is(current_setting('test.h_ok'), 'ok', 'an attendant can hand over a paid order');
select is(current_setting('test.a1_status'), 'completed', 'the order is completed');
select is(current_setting('test.a1_by'), '33333333-3333-4333-8333-333333333333', 'who handed it over is recorded');
select is(current_setting('test.a1_at'), 'true', 'when it was handed over is recorded');
select is(current_setting('test.h_again'), 'SF015', 'a completed order cannot be handed over again');
select is(current_setting('test.h_unpaid'), 'SF015', 'an unpaid order cannot be handed over');
select is(current_setting('test.h_out'), '42501', 'the owner of another shop cannot hand over an order');
select is(current_setting('test.h_unknown'), '42501', 'an unknown order gives the same refusal');
select is(current_setting('test.h_none'), '42501', 'a caller with no session is refused');
select is(current_setting('test.a3_status'), 'paid', 'the refused attempts changed nothing');
select is(current_setting('test.l_after') ~ '"status": "completed"', true, 'the buyer lookup shows the order as completed');

select is(current_setting('test.i_blank') || '/' || current_setting('test.blank_val'), 'ok/NULL', 'instructions of only spaces become empty');

select * from finish();

rollback;
