import type { Metadata } from 'next';
import Link from 'next/link';
import { notFound, redirect } from 'next/navigation';
import { z } from 'zod';
import { Alert } from '@/components/ui/alert';
import { AppShell } from '@/components/ui/app-shell';
import { buttonClasses } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { signOutAction } from '@/features/auth/actions';
import { formatMoney } from '@/features/catalogue/money';
import { categoryLabels } from '@/features/money/categories';
import { nairobiToday } from '@/features/money/dates';
import { formatSigned } from '@/features/money/format';
import {
  MAX_MONTHS_BACK,
  addMonths,
  monthLabel,
  monthStartOf,
  parseMonth,
} from '@/features/money/months';
import { getMonthReport } from '@/features/money/report-queries';
import { findMemberShop } from '@/features/shops/access';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { createSupabaseServerClient } from '@/lib/supabase/server';

export const metadata: Metadata = { title: 'Monthly report' };

type ReportPageProps = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ month?: string }>;
};

const currencyRowSchema = z.object({ currency_code: z.string() });

const fieldClass =
  'bg-paper text-ink border-line min-h-12 w-full rounded-lg border px-4 text-base font-normal';

export default async function ReportPage({ params, searchParams }: ReportPageProps) {
  const { slug } = await params;
  const { month: monthText } = await searchParams;
  if (!SHOP_LINK_PATTERN.test(slug)) {
    notFound();
  }

  const supabase = await createSupabaseServerClient();
  const { data: userData, error: userError } = await supabase.auth.getUser();
  if (userError || !userData.user) {
    redirect('/login');
  }

  const found = await findMemberShop(supabase, slug);
  if (!found) {
    notFound();
  }
  const { shop } = found;

  const shell = {
    title: 'Monthly report',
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
          <p className="text-ink-soft text-base">Only the owner and managers can see reports.</p>
        </Card>
      </AppShell>
    );
  }

  const today = nairobiToday();
  const current = monthStartOf(today);
  const earliest = addMonths(current, -MAX_MONTHS_BACK);
  const month = parseMonth(monthText, today);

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
  const money = (minor: number) => formatMoney(minor, code, units);
  const signed = (minor: number) => formatSigned(minor, code, units);

  const report = await getMonthReport(supabase, shop.id, month);

  return (
    <AppShell {...shell}>
      <Card>
        <h2 className="font-display text-title text-ink">{shop.name}</h2>
        <h3 className="font-display text-ink text-lg">{monthLabel(month)}</h3>
        <form method="get" className="flex flex-col gap-3 sm:flex-row sm:items-end">
          <label className="flex flex-1 flex-col gap-1 text-base font-semibold">
            Month
            <input
              name="month"
              type="month"
              defaultValue={month.slice(0, 7)}
              min={earliest.slice(0, 7)}
              max={current.slice(0, 7)}
              className={fieldClass}
            />
          </label>
          <button type="submit" className={buttonClasses('secondary', 'w-full sm:w-auto')}>
            Show this month
          </button>
        </form>
        <div className="flex flex-col gap-3 sm:flex-row">
          {month > earliest ? (
            <Link
              href={`/dashboard/report/${shop.slug}?month=${addMonths(month, -1).slice(0, 7)}`}
              className={buttonClasses('secondary', 'w-full sm:w-auto')}
            >
              Earlier month
            </Link>
          ) : null}
          {month < current ? (
            <Link
              href={`/dashboard/report/${shop.slug}?month=${addMonths(month, 1).slice(0, 7)}`}
              className={buttonClasses('secondary', 'w-full sm:w-auto')}
            >
              Later month
            </Link>
          ) : null}
        </div>
        <p className="text-ink-soft text-sm">
          Kenyan time. Money counts on the day it was received.
        </p>
      </Card>

      {report === null ? (
        <Alert tone="error">The report could not be loaded. Please try again.</Alert>
      ) : (
        <>
          {report.month_so_far ? (
            <Alert tone="info">
              This month is not finished yet. The figures are for the month so far.
            </Alert>
          ) : null}

          <Card>
            <h2 className="font-display text-title text-ink">Money received</h2>
            <p className="text-ink text-base">
              Orders paid: {report.orders.count}, cash {money(report.orders.cash_minor)}, M-Pesa{' '}
              {money(report.orders.mpesa_minor)}
            </p>
            <p className="text-ink text-base">
              Quick sales: {report.quick_sales.count}, cash {money(report.quick_sales.cash_minor)},
              M-Pesa {money(report.quick_sales.mpesa_minor)}
            </p>
            {report.quick_sales.discount_minor > 0 ? (
              <p className="text-ink-soft text-sm">
                Quick sales were sold for {money(report.quick_sales.discount_minor)} less than the
                list price.
              </p>
            ) : null}
            <p className="text-ink text-base">
              Debt payments received: cash {signed(report.debt_payments.cash_minor)}, M-Pesa{' '}
              {signed(report.debt_payments.mpesa_minor)}
            </p>
            <p className="text-ink text-base">
              Cash in total: {signed(report.money_in.cash_minor)}. M-Pesa in total:{' '}
              {signed(report.money_in.mpesa_minor)}
            </p>
            <p className="text-ink text-lg font-semibold">
              Total money received: {signed(report.money_in.total_minor)}
            </p>
            <p className="text-ink-soft text-sm">
              The part customers paid when they took goods on credit is counted here, as a debt
              payment.
            </p>
          </Card>

          <Card>
            <h2 className="font-display text-title text-ink">Credit and debts</h2>
            <p className="text-ink text-base">
              Sold on credit this month: {report.credit.sold_count} sales, worth{' '}
              {money(report.credit.sold_minor)}
            </p>
            <p className="text-ink text-base">
              Written off this month: {report.credit.written_off_count}, worth{' '}
              {money(report.credit.written_off_minor)}
            </p>
            <p className="text-ink text-lg font-semibold">
              Customers owe the shop now: {money(report.credit.owed_minor)} (
              {report.credit.owed_count} debts)
            </p>
            <p className="text-ink text-base">
              Of that, overdue: {money(report.credit.overdue_minor)}
            </p>
            <p className="text-ink-soft text-sm">
              What customers owe and what is overdue is the position today, whichever month you look
              at.
            </p>
            <Link
              href={`/dashboard/debts/${shop.slug}`}
              className={buttonClasses('secondary', 'w-full sm:w-auto')}
            >
              Open debts
            </Link>
          </Card>

          <Card>
            <h2 className="font-display text-title text-ink">Expenses</h2>
            {report.expenses.by_category.length > 0 ? (
              <ul className="flex flex-col gap-1">
                {report.expenses.by_category.map((item) => (
                  <li key={item.category} className="flex justify-between gap-3 text-base">
                    <span className="text-ink">{categoryLabels[item.category]}</span>
                    <span className="text-ink font-semibold">{money(item.total_minor)}</span>
                  </li>
                ))}
              </ul>
            ) : (
              <p className="text-ink-soft text-base">No expenses this month.</p>
            )}
            <p className="text-ink text-base">
              Paid in cash {money(report.expenses.cash_minor)}, by M-Pesa{' '}
              {money(report.expenses.mpesa_minor)}
            </p>
            <p className="text-ink text-lg font-semibold">
              Total expenses: {money(report.expenses.total_minor)}
            </p>
            {!report.includes_staff_pay ? (
              <p className="text-ink-soft text-sm">
                Staff pay is not included. Only the owner sees it.
              </p>
            ) : null}
          </Card>

          <Card>
            <h2 className="font-display text-title text-ink">Money received minus expenses</h2>
            <p className="text-ink text-lg font-semibold">{signed(report.net_minor)}</p>
            <p className="text-ink-soft text-sm">
              This is not your profit. It does not subtract what the goods cost you, and credit
              sales that are not paid yet are not in it.
              {report.profit ? ' Your estimated profit is below.' : ''}
            </p>
          </Card>

          {report.profit ? (
            <Card>
              <h2 className="font-display text-title text-ink">Estimated profit</h2>
              <p className="text-ink text-base">
                Sales earned: {signed(report.profit.sales_earned_minor)}
              </p>
              <p className="text-ink-soft text-sm">
                Orders paid, plus quick sales, plus everything sold on credit this month, minus
                debts written off this month.
              </p>
              <p className="text-ink text-base">
                Cost of the goods sold: {money(report.profit.cogs_minor)}
              </p>
              <p className="text-ink text-base">Expenses: {money(report.profit.expenses_minor)}</p>
              <p className="text-ink text-lg font-semibold">
                Estimated profit: {signed(report.profit.profit_minor)}
              </p>
              {report.profit.missing_cost_units > 0 ? (
                <Alert tone="info">
                  {report.profit.missing_cost_units}{' '}
                  {report.profit.missing_cost_units === 1 ? 'item sold has' : 'items sold have'} no
                  cost yet ({report.profit.missing_cost_items.slice(0, 10).join(', ')}
                  {report.profit.missing_cost_items.length > 10
                    ? ` and ${report.profit.missing_cost_items.length - 10} more`
                    : ''}
                  ). They count as costing nothing, so the profit is too high by what they cost.{' '}
                  <Link
                    href={`/dashboard/costs/${shop.slug}`}
                    className="text-primary font-semibold underline underline-offset-4"
                  >
                    Add costs
                  </Link>
                </Alert>
              ) : null}
              <p className="text-ink-soft text-xs">
                This is an estimate. Each sale uses the cost that was in effect on its day, not the
                exact price of the batch it came from.
              </p>
            </Card>
          ) : null}

          <Card>
            <h2 className="font-display text-title text-ink">Best selling items</h2>
            {report.top_items.length === 0 ? (
              <p className="text-ink-soft text-base">Nothing was sold this month.</p>
            ) : (
              <ol className="flex flex-col gap-1">
                {report.top_items.map((item) => (
                  <li key={item.product_name} className="flex justify-between gap-3 text-base">
                    <span className="text-ink">{item.product_name}</span>
                    <span className="text-ink font-semibold">{item.quantity}</span>
                  </li>
                ))}
              </ol>
            )}
            <p className="text-ink-soft text-xs">
              Counts items from paid orders, quick sales and credit sales, all sizes and colours of
              a product together. Cancelled sales are left out.
            </p>
          </Card>
        </>
      )}
    </AppShell>
  );
}
