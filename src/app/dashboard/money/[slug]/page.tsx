import type { Metadata } from 'next';
import Link from 'next/link';
import { notFound, redirect } from 'next/navigation';
import { z } from 'zod';
import { Alert } from '@/components/ui/alert';
import { AppShell } from '@/components/ui/app-shell';
import { Badge } from '@/components/ui/badge';
import { buttonClasses } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { signOutAction } from '@/features/auth/actions';
import { formatMoney } from '@/features/catalogue/money';
import { findMemberShop } from '@/features/shops/access';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { addExpenseAction, voidExpenseAction, voidQuickSaleAction } from '@/features/money/actions';
import {
  EXPENSE_SOURCES,
  categoriesFor,
  categoryLabels,
  sourceLabels,
} from '@/features/money/categories';
import {
  BACKDATE_DAYS,
  MAX_DAYS_BACK,
  addDays,
  dayLabel,
  nairobiToday,
  parseDay,
} from '@/features/money/dates';
import { problemMessage } from '@/features/money/errors';
import { formatSigned } from '@/features/money/format';
import { getDailySummary, getDayExpenses, getDayQuickSales } from '@/features/money/queries';
import { createSupabaseServerClient } from '@/lib/supabase/server';

export const metadata: Metadata = { title: 'Money' };

type MoneyPageProps = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ date?: string; saved?: string; problem?: string }>;
};

const currencyRowSchema = z.object({ currency_code: z.string() });

const fieldClass =
  'bg-paper text-ink border-line min-h-12 w-full rounded-lg border px-4 text-base font-normal';

function timeLabel(iso: string): string {
  return new Date(iso).toLocaleTimeString('en-KE', {
    timeZone: 'Africa/Nairobi',
    hour: '2-digit',
    minute: '2-digit',
  });
}

export default async function MoneyPage({ params, searchParams }: MoneyPageProps) {
  const { slug } = await params;
  const { date: dateText, saved, problem } = await searchParams;
  if (!SHOP_LINK_PATTERN.test(slug)) {
    notFound();
  }

  const supabase = await createSupabaseServerClient();
  const { data: userData, error: userError } = await supabase.auth.getUser();
  if (userError || !userData.user) {
    redirect('/login');
  }

  /* Someone who is not on this shop's team gets the same not found page as for a missing shop */
  const found = await findMemberShop(supabase, slug);
  if (!found) {
    notFound();
  }
  const { shop } = found;

  const shell = {
    title: 'Money',
    userEmail: found.user.email,
    signOut: signOutAction,
    backHref: '/dashboard',
    backLabel: 'Back to your shops',
  };

  /* Only used to decide what to show. The database refuses everybody else. */
  if (shop.role === 'attendant') {
    return (
      <AppShell {...shell}>
        <Card>
          <h2 className="font-display text-title text-ink">{shop.name}</h2>
          <p className="text-ink-soft text-base">
            Only the owner and managers can see sales, expenses and the daily summary.
          </p>
        </Card>
      </AppShell>
    );
  }
  const isOwner = shop.role === 'owner';

  const today = nairobiToday();
  const day = parseDay(dateText, today);
  const earliestForm = addDays(today, -BACKDATE_DAYS);
  const formDay = day >= earliestForm ? day : today;

  const { data: shopRow } = await supabase
    .from('shops')
    .select('currency_code')
    .eq('id', shop.id)
    .maybeSingle();
  const currency = currencyRowSchema.safeParse(shopRow);
  if (!currency.success) {
    notFound();
  }
  const code = currency.data.currency_code;
  const units = await getCurrencyMinorUnits(code);

  const summary = await getDailySummary(supabase, shop.id, day);
  const expenses = await getDayExpenses(supabase, shop.id, day);
  const quickSales = await getDayQuickSales(supabase, shop.id, day);
  const money = (minor: number) => formatMoney(minor, code, units);
  const message = problemMessage(problem);

  return (
    <AppShell {...shell}>
      {saved ? <Alert tone="success">Saved.</Alert> : null}
      {message ? <Alert tone="error">{message}</Alert> : null}

      <Card>
        <h2 className="font-display text-title text-ink">{shop.name}</h2>
        <div className="flex flex-col gap-3 sm:flex-row">
          <Link
            href={`/dashboard/quick-sale/${shop.slug}`}
            className={buttonClasses('secondary', 'w-full sm:w-auto')}
          >
            Record a quick sale
          </Link>
          {isOwner ? (
            <Link
              href={`/dashboard/cash-up/${shop.slug}`}
              className={buttonClasses('secondary', 'w-full sm:w-auto')}
            >
              Cash up
            </Link>
          ) : null}
        </div>
        <form method="get" className="flex flex-col gap-3 sm:flex-row sm:items-end">
          <label className="flex flex-1 flex-col gap-1 text-base font-semibold">
            Day
            <input
              name="date"
              type="date"
              defaultValue={day}
              min={addDays(today, -MAX_DAYS_BACK)}
              max={today}
              className={fieldClass}
            />
          </label>
          <button type="submit" className={buttonClasses('secondary', 'w-full sm:w-auto')}>
            Show this day
          </button>
        </form>
        <p className="text-ink-soft text-sm">Showing {dayLabel(day)}, in Kenyan time.</p>
        {summary?.day_closed ? <Badge tone="muted">Cash for this day is counted</Badge> : null}
      </Card>

      {summary ? (
        <>
          <Card>
            <h2 className="font-display text-title text-ink">Sales</h2>
            <p className="text-ink text-base">Orders paid: {summary.sales.orders_count}</p>
            <p className="text-ink text-base">M-Pesa: {money(summary.sales.mpesa_minor)}</p>
            <p className="text-ink text-base">Cash: {money(summary.sales.cash_minor)}</p>
            <p className="text-ink text-base font-semibold">
              Orders total: {money(summary.sales.total_minor)}
            </p>
            <p className="text-ink text-base">Quick sales: {summary.quick_sales.count}</p>
            <p className="text-ink text-base">
              Quick sales M-Pesa: {money(summary.quick_sales.mpesa_minor)}
            </p>
            <p className="text-ink text-base">
              Quick sales cash: {money(summary.quick_sales.cash_minor)}
            </p>
            <p className="text-ink text-base font-semibold">
              Quick sales total: {money(summary.quick_sales.total_minor)}
            </p>
            {summary.quick_sales.discount_minor > 0 ? (
              <p className="text-ink-soft text-sm">
                Quick sales were sold for {money(summary.quick_sales.discount_minor)} less than the
                list price.
              </p>
            ) : null}
            <p className="text-ink text-lg font-semibold">
              Total sales: {money(summary.sales.total_minor + summary.quick_sales.total_minor)}
            </p>
          </Card>

          <Card>
            <h2 className="font-display text-title text-ink">Expenses</h2>
            <p className="text-ink text-base">Paid in cash: {money(summary.expenses.cash_minor)}</p>
            <p className="text-ink text-base">
              Paid by M-Pesa: {money(summary.expenses.mpesa_minor)}
            </p>
            {summary.expenses.by_category.length > 0 ? (
              <ul className="flex flex-col gap-1">
                {summary.expenses.by_category.map((item) => (
                  <li key={item.category} className="flex justify-between gap-3 text-base">
                    <span className="text-ink">{categoryLabels[item.category]}</span>
                    <span className="text-ink font-semibold">{money(item.total_minor)}</span>
                  </li>
                ))}
              </ul>
            ) : (
              <p className="text-ink-soft text-base">No expenses on this day.</p>
            )}
            <p className="text-ink text-lg font-semibold">
              Total expenses: {money(summary.expenses.total_minor)}
            </p>
            {!summary.includes_staff_pay ? (
              <p className="text-ink-soft text-sm">
                Staff pay is not included. Only the owner sees it.
              </p>
            ) : null}
          </Card>

          <Card>
            <h2 className="font-display text-title text-ink">Result for the day</h2>
            <p className="text-ink text-lg font-semibold">
              Sales minus expenses: {formatSigned(summary.net_minor, code, units)}
            </p>
            <p className="text-ink-soft text-sm">
              This counts orders marked paid on this day and quick sales recorded on this day.
            </p>
          </Card>
        </>
      ) : (
        <Alert tone="error">The summary could not be loaded. Please try again.</Alert>
      )}

      <Card>
        <h2 className="font-display text-title text-ink">Quick sales on this day</h2>
        {quickSales.length === 0 ? (
          <p className="text-ink-soft text-base">Nothing recorded for this day.</p>
        ) : (
          <ul className="flex flex-col gap-4">
            {quickSales.map((sale) => (
              <li
                key={sale.id}
                className="border-hairline flex flex-col gap-2 border-b pb-4 last:border-b-0 last:pb-0"
              >
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className={sale.voided_at ? 'text-ink-soft line-through' : 'text-ink'}>
                    {timeLabel(sale.created_at)}, {sourceLabels[sale.method]}, received{' '}
                    {money(sale.received_minor)}
                  </span>
                  {sale.voided_at ? <Badge tone="muted">Cancelled</Badge> : null}
                </div>
                <ul className="text-ink-soft flex flex-col gap-1 text-sm">
                  {sale.items.map((item) => (
                    <li key={`${sale.id}-${item.product_name}-${item.variant_label}`}>
                      {item.quantity} x {item.product_name}, {item.variant_label}
                    </li>
                  ))}
                </ul>
                {sale.received_minor < sale.list_total_minor ? (
                  <p className="text-ink-soft text-sm">
                    List price {money(sale.list_total_minor)}, lowered by{' '}
                    {money(sale.list_total_minor - sale.received_minor)}.
                  </p>
                ) : null}
                {sale.note ? <p className="text-ink-soft text-sm">{sale.note}</p> : null}
                {sale.void_reason ? (
                  <p className="text-ink-soft text-sm">Cancelled because: {sale.void_reason}</p>
                ) : null}
                {isOwner && !sale.voided_at ? (
                  <form action={voidQuickSaleAction} className="flex flex-col gap-2 sm:flex-row">
                    <input type="hidden" name="quickSaleId" value={sale.id} />
                    <input type="hidden" name="slug" value={shop.slug} />
                    <input type="hidden" name="date" value={day} />
                    <input
                      name="reason"
                      type="text"
                      required
                      minLength={3}
                      maxLength={200}
                      placeholder="Why cancel it?"
                      className={fieldClass}
                    />
                    <button
                      type="submit"
                      className={buttonClasses('secondary', 'w-full sm:w-auto')}
                    >
                      Cancel sale
                    </button>
                  </form>
                ) : null}
              </li>
            ))}
          </ul>
        )}
      </Card>

      <Card>
        <h2 className="font-display text-title text-ink">Add an expense</h2>
        <form action={addExpenseAction} className="flex flex-col gap-4">
          <input type="hidden" name="shopId" value={shop.id} />
          <input type="hidden" name="slug" value={shop.slug} />
          <label className="flex flex-col gap-1 text-base font-semibold">
            What was it for?
            <select name="category" className={fieldClass} defaultValue="stock_purchase">
              {categoriesFor(isOwner).map((category) => (
                <option key={category} value={category}>
                  {categoryLabels[category]}
                </option>
              ))}
            </select>
          </label>
          <label className="flex flex-col gap-1 text-base font-semibold">
            Amount ({code})
            <input
              name="amount"
              type="text"
              inputMode="decimal"
              required
              maxLength={20}
              placeholder="500"
              className={fieldClass}
            />
          </label>
          <label className="flex flex-col gap-1 text-base font-semibold">
            Paid from
            <select name="source" className={fieldClass} defaultValue="cash">
              {EXPENSE_SOURCES.map((source) => (
                <option key={source} value={source}>
                  {sourceLabels[source]}
                </option>
              ))}
            </select>
          </label>
          <label className="flex flex-col gap-1 text-base font-semibold">
            Date (today or up to {BACKDATE_DAYS} days back)
            <input
              name="date"
              type="date"
              required
              defaultValue={formDay}
              min={earliestForm}
              max={today}
              className={fieldClass}
            />
          </label>
          <label className="flex flex-col gap-1 text-base font-semibold">
            Note (needed for Other)
            <input name="note" type="text" maxLength={200} className={fieldClass} />
          </label>
          <button type="submit" className={buttonClasses('primary', 'w-full')}>
            Save expense
          </button>
        </form>
      </Card>

      <Card>
        <h2 className="font-display text-title text-ink">Expenses on this day</h2>
        {expenses.length === 0 ? (
          <p className="text-ink-soft text-base">Nothing recorded for this day.</p>
        ) : (
          <ul className="flex flex-col gap-4">
            {expenses.map((expense) => (
              <li
                key={expense.id}
                className="border-hairline flex flex-col gap-2 border-b pb-4 last:border-b-0 last:pb-0"
              >
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className={expense.voided_at ? 'text-ink-soft line-through' : 'text-ink'}>
                    {categoryLabels[expense.category]}, {money(expense.amount_minor)},{' '}
                    {sourceLabels[expense.paid_from]}
                  </span>
                  {expense.voided_at ? <Badge tone="muted">Cancelled</Badge> : null}
                </div>
                {expense.note ? <p className="text-ink-soft text-sm">{expense.note}</p> : null}
                {expense.void_reason ? (
                  <p className="text-ink-soft text-sm">Cancelled because: {expense.void_reason}</p>
                ) : null}
                {isOwner && !expense.voided_at ? (
                  <form action={voidExpenseAction} className="flex flex-col gap-2 sm:flex-row">
                    <input type="hidden" name="expenseId" value={expense.id} />
                    <input type="hidden" name="slug" value={shop.slug} />
                    <input type="hidden" name="date" value={day} />
                    <input
                      name="reason"
                      type="text"
                      required
                      minLength={3}
                      maxLength={200}
                      placeholder="Why cancel it?"
                      className={fieldClass}
                    />
                    <button
                      type="submit"
                      className={buttonClasses('secondary', 'w-full sm:w-auto')}
                    >
                      Cancel expense
                    </button>
                  </form>
                ) : null}
              </li>
            ))}
          </ul>
        )}
      </Card>
    </AppShell>
  );
}
