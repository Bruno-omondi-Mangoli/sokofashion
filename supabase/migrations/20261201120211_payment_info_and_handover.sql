/*
  Chunk 34: shop payment instructions and marking an order handed over (D090, D091).
  The owner writes where buyers should send M-Pesa. Any team member marks a paid
  order as handed over, and who and when are stored.
*/

alter table public.shops
  add column payment_instructions text,
  add constraint shops_payment_instructions_length check (
    payment_instructions is null or char_length(payment_instructions) between 1 and 300
  );

alter table public.orders
  add column completed_at timestamptz,
  add column completed_by uuid,
  add constraint orders_completed_rules check ((status = 'completed') = (completed_at is not null));

create or replace function public.set_shop_payment_instructions(target_shop_id uuid, new_text text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  clean text := nullif(pg_catalog.btrim(coalesce(new_text, '')), '');
begin
  if target_shop_id is null
     or not coalesce(public.has_shop_role(target_shop_id, array['owner']::public.shop_role[]), false) then
    raise exception 'Only the owner can change this' using errcode = '42501';
  end if;

  if clean is not null and pg_catalog.char_length(clean) > 300 then
    raise exception 'That text is too long' using errcode = '22023';
  end if;

  update public.shops s
  set payment_instructions = clean
  where s.id = target_shop_id;

  return true;
end;
$function$;

revoke all on function public.set_shop_payment_instructions(uuid, text) from public, anon, authenticated;
grant execute on function public.set_shop_payment_instructions(uuid, text) to authenticated;

/* Any active team member hands over a paid order. It takes the same shop lock as payments and cancels. */
create or replace function public.mark_order_completed(target_order_id uuid)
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

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('orders:' || ord.shop_id::text));

  select * into ord
  from public.orders o
  where o.id = target_order_id
  for update;

  if ord.status <> 'paid' then
    raise exception 'Only a paid order can be handed over' using errcode = 'SF015';
  end if;

  update public.orders
  set status = 'completed',
      completed_at = pg_catalog.now(),
      completed_by = (select auth.uid())
  where id = ord.id;

  return true;
end;
$function$;

revoke all on function public.mark_order_completed(uuid) from public, anon, authenticated;
grant execute on function public.mark_order_completed(uuid) to authenticated;

/* The buyer lookup now also returns the shop's payment instructions */
create or replace function public.lookup_order(lookup_reference text, lookup_phone text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  clean_reference text := pg_catalog.upper(pg_catalog.btrim(coalesce(lookup_reference, '')));
  clean_phone text := pg_catalog.regexp_replace(coalesce(lookup_phone, ''), '[[:space:]-]', '', 'g');
  found_order public.orders%rowtype;
  failures integer;
  recent_total integer;
  result jsonb;
begin
  if clean_reference !~ '^SF-[ABCDEFGHJKMNPQRSTUVWXYZ2-9]{6}$' then
    return null;
  end if;

  if clean_phone ~ '^\+?254[17][0-9]{8}$' then
    clean_phone := pg_catalog.regexp_replace(clean_phone, '^\+', '');
  elsif clean_phone ~ '^0[17][0-9]{8}$' then
    clean_phone := '254' || pg_catalog.substr(clean_phone, 2);
  else
    return null;
  end if;

  select pg_catalog.count(*) into failures
  from public.order_lookup_attempts a
  where a.phone = clean_phone
    and a.attempted_at > pg_catalog.now() - interval '1 hour';

  if failures >= 10 then
    return null;
  end if;

  select * into found_order
  from public.orders o
  where o.reference = clean_reference
    and o.buyer_phone = clean_phone;

  if not found then
    select pg_catalog.count(*) into recent_total
    from public.order_lookup_attempts a
    where a.attempted_at > pg_catalog.now() - interval '1 hour';

    if recent_total < 5000 then
      delete from public.order_lookup_attempts a
      where a.attempted_at < pg_catalog.now() - interval '1 day';

      insert into public.order_lookup_attempts (phone) values (clean_phone);
    end if;
    return null;
  end if;

  select pg_catalog.jsonb_build_object(
    'reference', found_order.reference,
    'status', case
      when found_order.status = 'awaiting_payment' and found_order.expires_at <= pg_catalog.now() then 'expired'
      else found_order.status::text
    end,
    'payment_status', (
      select p.status::text
      from public.payments p
      where p.order_id = found_order.id
      order by p.submitted_at desc, p.id desc
      limit 1
    ),
    'shop', pg_catalog.jsonb_build_object(
      'name', s.name,
      'slug', s.slug,
      'payment_instructions', s.payment_instructions
    ),
    'delivery_method', found_order.delivery_method,
    'delivery_note', found_order.delivery_note,
    'currency_code', found_order.currency_code,
    'subtotal_minor', found_order.subtotal_minor,
    'delivery_fee_minor', found_order.delivery_fee_minor,
    'total_minor', found_order.total_minor,
    'expires_at', found_order.expires_at,
    'created_at', found_order.created_at,
    'items', coalesce((
      select pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object(
          'product_name', i.product_name,
          'variant_label', i.variant_label,
          'quantity', i.quantity,
          'unit_price_minor', i.unit_price_minor
        )
        order by i.product_name, i.variant_label
      )
      from public.order_items i
      where i.order_id = found_order.id
    ), '[]'::jsonb)
  )
  into result
  from public.shops s
  where s.id = found_order.shop_id;

  return result;
end;
$function$;

revoke all on function public.lookup_order(text, text) from public, anon, authenticated;
grant execute on function public.lookup_order(text, text) to anon, authenticated;
