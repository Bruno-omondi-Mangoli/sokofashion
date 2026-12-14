/*
  Chunk 40: the monthly report (D105). Read only, owner and manager.
  Money counts on the day it was received. Staff pay is hidden from managers.
*/

create function public.get_month_report(target_shop_id uuid, month_start date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  today_nairobi date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date;
  this_month date := (pg_catalog.now() at time zone 'Africa/Nairobi')::date
    - (pg_catalog.date_part('day', (pg_catalog.now() at time zone 'Africa/Nairobi')::date)::integer - 1);
  month_end date;
  is_owner boolean;
  ord_count bigint;
  ord_cash bigint;
  ord_mpesa bigint;
  q_count bigint;
  q_cash bigint;
  q_mpesa bigint;
  q_discount bigint;
  d_cash bigint;
  d_mpesa bigint;
  sold_count bigint;
  sold_minor bigint;
  off_count bigint;
  off_minor bigint;
  owed_count bigint;
  owed_minor bigint;
  overdue_minor bigint;
  exp_total bigint;
  exp_cash bigint;
  exp_mpesa bigint;
  by_category jsonb;
  top jsonb;
begin
  if target_shop_id is null
     or not coalesce(public.has_shop_role(target_shop_id, array['owner', 'manager']::public.shop_role[]), false) then
    raise exception 'Only the owner or a manager can see this' using errcode = '42501';
  end if;

  is_owner := coalesce(public.has_shop_role(target_shop_id, array['owner']::public.shop_role[]), false);

  if month_start is null
     or pg_catalog.date_part('day', month_start) <> 1
     or month_start > this_month
     or month_start < (this_month - interval '24 months')::date then
    raise exception 'Please choose a valid month' using errcode = '22023';
  end if;

  month_end := (month_start + interval '1 month')::date - 1;

  select
    pg_catalog.count(*),
    coalesce(pg_catalog.sum(o.total_minor) filter (where o.paid_method = 'cash'), 0)::bigint,
    coalesce(pg_catalog.sum(o.total_minor) filter (where o.paid_method = 'mpesa'), 0)::bigint
  into ord_count, ord_cash, ord_mpesa
  from public.orders o
  where o.shop_id = target_shop_id
    and o.status in ('paid', 'completed')
    and o.paid_at is not null
    and (o.paid_at at time zone 'Africa/Nairobi')::date between month_start and month_end;

  select
    pg_catalog.count(*),
    coalesce(pg_catalog.sum(q.received_minor) filter (where q.method = 'cash'), 0)::bigint,
    coalesce(pg_catalog.sum(q.received_minor) filter (where q.method = 'mpesa'), 0)::bigint,
    coalesce(pg_catalog.sum(q.list_total_minor - q.received_minor), 0)::bigint
  into q_count, q_cash, q_mpesa, q_discount
  from public.quick_sales q
  where q.shop_id = target_shop_id
    and q.voided_at is null
    and q.sale_date between month_start and month_end;

  select
    coalesce(pg_catalog.sum(p.amount_minor) filter (where p.method = 'cash'), 0)::bigint,
    coalesce(pg_catalog.sum(p.amount_minor) filter (where p.method = 'mpesa'), 0)::bigint
  into d_cash, d_mpesa
  from public.debt_payments p
  where p.shop_id = target_shop_id
    and p.pay_date between month_start and month_end;

  select pg_catalog.count(*), coalesce(pg_catalog.sum(c.list_total_minor), 0)::bigint
  into sold_count, sold_minor
  from public.credit_sales c
  where c.shop_id = target_shop_id
    and c.voided_at is null
    and c.sale_date between month_start and month_end;

  select
    pg_catalog.count(*),
    coalesce(pg_catalog.sum(c.list_total_minor - public.credit_sale_paid(c.id)), 0)::bigint
  into off_count, off_minor
  from public.credit_sales c
  where c.shop_id = target_shop_id
    and c.written_off_at is not null
    and (c.written_off_at at time zone 'Africa/Nairobi')::date between month_start and month_end;

  select
    pg_catalog.count(*) filter (where x.bal > 0),
    coalesce(pg_catalog.sum(x.bal) filter (where x.bal > 0), 0)::bigint,
    coalesce(pg_catalog.sum(x.bal) filter (where x.bal > 0 and x.due_date < today_nairobi), 0)::bigint
  into owed_count, owed_minor, overdue_minor
  from (
    select c.due_date, c.list_total_minor - public.credit_sale_paid(c.id) as bal
    from public.credit_sales c
    where c.shop_id = target_shop_id
      and c.voided_at is null
      and c.written_off_at is null
  ) x;

  select
    coalesce(pg_catalog.sum(e.amount_minor), 0)::bigint,
    coalesce(pg_catalog.sum(e.amount_minor) filter (where e.paid_from = 'cash'), 0)::bigint,
    coalesce(pg_catalog.sum(e.amount_minor) filter (where e.paid_from = 'mpesa'), 0)::bigint
  into exp_total, exp_cash, exp_mpesa
  from public.expenses e
  where e.shop_id = target_shop_id
    and e.voided_at is null
    and e.spent_on between month_start and month_end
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
      and e.voided_at is null
      and e.spent_on between month_start and month_end
      and (is_owner or e.category <> 'staff_pay')
    group by e.category
  ) c;

  select coalesce(
    pg_catalog.jsonb_agg(
      pg_catalog.jsonb_build_object('product_name', t.name, 'quantity', t.qty)
      order by t.qty desc, t.name
    ),
    '[]'::jsonb
  )
  into top
  from (
    select u.name, pg_catalog.sum(u.qty)::bigint as qty
    from (
      select i.product_name as name, i.quantity::bigint as qty
      from public.order_items i
      join public.orders o on o.id = i.order_id
      where o.shop_id = target_shop_id
        and o.status in ('paid', 'completed')
        and o.paid_at is not null
        and (o.paid_at at time zone 'Africa/Nairobi')::date between month_start and month_end
      union all
      select i.product_name, i.quantity::bigint
      from public.quick_sale_items i
      join public.quick_sales q on q.id = i.quick_sale_id
      where q.shop_id = target_shop_id
        and q.voided_at is null
        and q.sale_date between month_start and month_end
      union all
      select i.product_name, i.quantity::bigint
      from public.credit_sale_items i
      join public.credit_sales c on c.id = i.credit_sale_id
      where c.shop_id = target_shop_id
        and c.voided_at is null
        and c.sale_date between month_start and month_end
    ) u
    group by u.name
    order by qty desc, u.name
    limit 10
  ) t;

  return pg_catalog.jsonb_build_object(
    'month_start', month_start,
    'month_end', month_end,
    'month_so_far', month_start = this_month,
    'includes_staff_pay', is_owner,
    'orders', pg_catalog.jsonb_build_object('count', ord_count, 'cash_minor', ord_cash, 'mpesa_minor', ord_mpesa),
    'quick_sales', pg_catalog.jsonb_build_object(
      'count', q_count, 'cash_minor', q_cash, 'mpesa_minor', q_mpesa, 'discount_minor', q_discount
    ),
    'debt_payments', pg_catalog.jsonb_build_object('cash_minor', d_cash, 'mpesa_minor', d_mpesa),
    'money_in', pg_catalog.jsonb_build_object(
      'cash_minor', ord_cash + q_cash + d_cash,
      'mpesa_minor', ord_mpesa + q_mpesa + d_mpesa,
      'total_minor', ord_cash + ord_mpesa + q_cash + q_mpesa + d_cash + d_mpesa
    ),
    'credit', pg_catalog.jsonb_build_object(
      'sold_count', sold_count,
      'sold_minor', sold_minor,
      'written_off_count', off_count,
      'written_off_minor', off_minor,
      'owed_count', owed_count,
      'owed_minor', owed_minor,
      'overdue_minor', overdue_minor
    ),
    'expenses', pg_catalog.jsonb_build_object(
      'total_minor', exp_total,
      'cash_minor', exp_cash,
      'mpesa_minor', exp_mpesa,
      'by_category', by_category
    ),
    'top_items', top,
    'net_minor', ord_cash + ord_mpesa + q_cash + q_mpesa + d_cash + d_mpesa - exp_total
  );
end;
$function$;

revoke all on function public.get_month_report(uuid, date) from public, anon;
grant execute on function public.get_month_report(uuid, date) to authenticated;
