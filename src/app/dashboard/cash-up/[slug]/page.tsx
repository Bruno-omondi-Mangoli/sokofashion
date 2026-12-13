import type { Metadata } from 'next';
import { notFound, redirect } from 'next/navigation';
import { z } from 'zod';
import { Alert } from '@/components/ui/alert';
import { AppShell } from '@/components/ui/app-shell';
import { Badge } from '@/components/ui/badge';
import { buttonClasses } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { signOutAction } from '@/features/auth/actions';
import { formatMoney } from '@/features/catalogue/money';
import { confirmCashUpAction, voidCashUpAction } from '@/features/money/actions';
import { BACKDATE_DAYS, addDays, dayLabel, nairobiToday, parseDay } from '@/features/money/dates';
import { problemMessage } from '@/features/money/errors';
import { formatSigned } from '@/features/money/format';
import { getClosingCountReport } from '@/features/money/count-queries';
import { getCashUpPreview, getRecentCashUps } from '@/features/money/queries';
import { findMemberShop } from '@/features/shops/access';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { createSupabaseServerClient } from '@/lib/supabase/server';

export const metadata: Metadata = { title: 'Cash up' };

type CashUpPageProps = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ date?: string; saved?: string; problem?: string }>;
};

const currencyRowSchema = z.object({ currency_code: z.string() });

const fieldClass =
  'bg-paper text-ink border-line min-h-12 w-full rounded-lg border px-4 text-base font-normal';

export default async function CashUpPage({ params, searchParams }: CashUpPageProps) {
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

  const found = await findMemberShop(supabase, slug);
  if (!found) {
    notFound();
  }
  const { shop } = found;

  const shell = {
    title: 'Cash up',
    userEmail: found.user.email,
    signOut: signOutAction,
    backHref: '/dashboard',
    backLabel: 'Back to your shops',
  };

  /* Only used to decide what to show. The database refuses everybody else. */
  if (shop.role !== 'owner') {
    return (
      <AppShell {...shell}>
        <Card>
          <h2 className="font-display text-title text-ink">{shop.name}</h2>
          <p className="text-ink-soft text-base">Only the owner can do the cash up.</p>
        </Card>
      </AppShell>
    );
  }

  const today = nairobiToday();
  const parsedDay = parseDay(dateText, today);
  const day = parsedDay >= addDays(today, -BACKDATE_DAYS) ? parsedDay : today;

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

  const result = await getCashUpPreview(supabase, shop.id, day);
  const recent = await getRecentCashUps(supabase, shop.id);
  const counts = await getClosingCountReport(supabase, shop.id, day);
  const latestId = recent.find((item) => !item.voided_at)?.id ?? null;
  const message = problemMessage(problem);

  return (
    <AppShell {...shell}>
      {saved ? <Alert tone="success">Saved.</Alert> : null}
      {message ? <Alert tone="error">{message}</Alert> : null}

      <Card>
        <h2 className="font-display text-title text-ink">{shop.name}</h2>
        <form method="get" className="flex flex-col gap-3 sm:flex-row sm:items-end">
          <label className="flex flex-1 flex-col gap-1 text-base font-semibold">
            Count the cash up to this day
            <input
              name="date"
              type="date"
              defaultValue={day}
              min={addDays(today, -BACKDATE_DAYS)}
              max={today}
              className={fieldClass}
            />
          </label>
          <button type="submit" className={buttonClasses('secondary', 'w-full sm:w-auto')}>
            Show this day
          </button>
        </form>
        <p className="text-ink-soft text-sm">Showing {dayLabel(day)}, in Kenyan time.</p>
      </Card>

      {result.status === 'counted' ? (
        <Alert tone="error">That day is already counted. Choose a later day.</Alert>
      ) : null}
      {result.status === 'error' ? (
        <Alert tone="error">The figures could not be loaded. Please try again.</Alert>
      ) : null}

      {result.status === 'ok' ? (
        <>
          <Card>
            <h2 className="font-display text-title text-ink">What the cash should be</h2>
            <p className="text-ink-soft text-sm">
              Covers {dayLabel(result.preview.from_date)} to {dayLabel(result.preview.up_to_date)}.
            </p>
            {result.preview.first_cash_up ? (
              <p className="text-ink text-base">
                This is your first cash up. Type the cash you started the day with below.
              </p>
            ) : (
              <p className="text-ink text-base">
                Cash left from the last cash up: {money(result.preview.opening_float_minor)}
              </p>
            )}
            <p className="text-ink text-base">
              Cash from paid orders: {money(result.preview.cash_orders_minor)}
            </p>
            <p className="text-ink text-base">
              Cash from quick sales: {money(result.preview.cash_quick_minor)}
            </p>
            <p className="text-ink text-base">
              Cash from debt payments: {formatSigned(result.preview.cash_debt_minor, code, units)}
            </p>
            <p className="text-ink text-base">
              Cash expenses: {money(result.preview.cash_expenses_minor)}
            </p>
            <p className="text-ink text-lg font-semibold">
              {result.preview.first_cash_up
                ? `Expected without your starting cash: ${formatSigned(result.preview.expected_minor, code, units)}`
                : `Expected cash: ${formatSigned(result.preview.expected_minor, code, units)}`}
            </p>
            {result.preview.discounts_minor > 0 ? (
              <p className="text-ink-soft text-sm">
                Quick sales were sold for {money(result.preview.discounts_minor)} less than the list
                price in this period. Check the notes on the Money page.
              </p>
            ) : null}
          </Card>

          <Card>
            <h2 className="font-display text-title text-ink">Count the cash</h2>
            <p className="text-ink-soft text-sm">
              After you confirm, cash sales, cash payments and cash expenses for these days are
              locked. M-Pesa is not affected.
            </p>
            <form action={confirmCashUpAction} className="flex flex-col gap-4">
              <input type="hidden" name="shopId" value={shop.id} />
              <input type="hidden" name="slug" value={shop.slug} />
              <input type="hidden" name="day" value={day} />
              {result.preview.first_cash_up ? (
                <label className="flex flex-col gap-1 text-base font-semibold">
                  Cash you started the day with ({code})
                  <input
                    name="openingFloat"
                    type="text"
                    inputMode="decimal"
                    required
                    maxLength={20}
                    placeholder="0"
                    className={fieldClass}
                  />
                </label>
              ) : (
                <input type="hidden" name="openingFloat" value="" />
              )}
              <label className="flex flex-col gap-1 text-base font-semibold">
                Cash you counted ({code})
                <input
                  name="counted"
                  type="text"
                  inputMode="decimal"
                  required
                  maxLength={20}
                  className={fieldClass}
                />
              </label>
              <label className="flex flex-col gap-1 text-base font-semibold">
                Cash you take out, to bank or take home ({code})
                <input
                  name="takenOut"
                  type="text"
                  inputMode="decimal"
                  maxLength={20}
                  placeholder="0"
                  className={fieldClass}
                />
              </label>
              <label className="flex flex-col gap-1 text-base font-semibold">
                Note (needed if the count is different from the expected cash)
                <input name="note" type="text" maxLength={200} className={fieldClass} />
              </label>
              <button type="submit" className={buttonClasses('primary', 'w-full')}>
                Confirm cash up
              </button>
            </form>
          </Card>
        </>
      ) : null}

      <Card>
        <h2 className="font-display text-title text-ink">Closing counts on this day</h2>
        {counts.length === 0 ? (
          <p className="text-ink-soft text-base">Nobody saved a count on this day.</p>
        ) : (
          <ul className="flex flex-col gap-4">
            {counts.map((count) => {
              const different = count.items.filter(
                (item) => item.counted_qty !== null && item.counted_qty !== item.expected_qty,
              );
              const notCounted = count.items.filter((item) => item.counted_qty === null);
              const stockValue = count.items.reduce(
                (sum, item) =>
                  item.counted_qty === null
                    ? sum
                    : sum + (item.counted_qty - item.expected_qty) * item.unit_price_minor,
                0,
              );
              return (
                <li
                  key={count.id}
                  className="border-hairline flex flex-col gap-2 border-b pb-4 last:border-b-0 last:pb-0"
                >
                  <p className="text-ink text-base font-semibold">
                    {new Date(count.created_at).toLocaleTimeString('en-KE', {
                      timeZone: 'Africa/Nairobi',
                      hour: '2-digit',
                      minute: '2-digit',
                    })}
                    , counted by the {count.counted_by_role}
                  </p>
                  <p className="text-ink text-base">
                    Cash counted {money(count.counted_cash_minor)}, expected{' '}
                    {money(count.expected_cash_minor)}, difference{' '}
                    {formatSigned(count.cash_difference_minor, code, units)}
                  </p>
                  {!count.float_known ? (
                    <p className="text-ink-soft text-sm">
                      No cash up exists yet, so the expected cash leaves out the cash the shop
                      started with.
                    </p>
                  ) : null}
                  {count.cash_after_minor !== 0 ? (
                    <p className="text-ink-soft text-sm">
                      Cash recorded after this count:{' '}
                      {formatSigned(count.cash_after_minor, code, units)}
                    </p>
                  ) : null}
                  {count.counted_mpesa_minor === null ||
                  count.expected_mpesa_minor === null ||
                  count.mpesa_difference_minor === null ? (
                    <p className="text-ink-soft text-sm">M-Pesa not counted.</p>
                  ) : (
                    <p className="text-ink text-base">
                      M-Pesa counted {money(count.counted_mpesa_minor)}, expected{' '}
                      {money(count.expected_mpesa_minor)}, difference{' '}
                      {formatSigned(count.mpesa_difference_minor, code, units)}
                    </p>
                  )}
                  {count.mpesa_after_minor !== null && count.mpesa_after_minor !== 0 ? (
                    <p className="text-ink-soft text-sm">
                      M-Pesa recorded after this count:{' '}
                      {formatSigned(count.mpesa_after_minor, code, units)}
                    </p>
                  ) : null}
                  {different.length === 0 && notCounted.length === 0 ? (
                    <p className="text-ink-soft text-sm">Every item counted matches the system.</p>
                  ) : null}
                  {different.length > 0 ? (
                    <ul className="text-ink flex flex-col gap-1 text-sm">
                      {different.map((item) => (
                        <li key={item.product_name}>
                          {item.product_name}: counted {item.counted_qty}, system{' '}
                          {item.expected_qty}, worth{' '}
                          {formatSigned(
                            ((item.counted_qty ?? 0) - item.expected_qty) * item.unit_price_minor,
                            code,
                            units,
                          )}
                        </li>
                      ))}
                    </ul>
                  ) : null}
                  {different.length > 0 ? (
                    <p className="text-ink text-sm font-semibold">
                      Stock difference in money: {formatSigned(stockValue, code, units)}
                    </p>
                  ) : null}
                  {notCounted.length > 0 ? (
                    <p className="text-ink-soft text-sm">
                      Not counted: {notCounted.map((item) => item.product_name).join(', ')}
                    </p>
                  ) : null}
                  {count.note ? <p className="text-ink-soft text-sm">{count.note}</p> : null}
                </li>
              );
            })}
          </ul>
        )}
        <p className="text-ink-soft text-xs">
          Stock differences are worth the product list price. A count does not change the stock. Use
          a count correction on the product to fix it.
        </p>
      </Card>

      <Card>
        <h2 className="font-display text-title text-ink">Earlier cash ups</h2>
        {recent.length === 0 ? (
          <p className="text-ink-soft text-base">No cash up yet.</p>
        ) : (
          <ul className="flex flex-col gap-4">
            {recent.map((item) => (
              <li
                key={item.id}
                className="border-hairline flex flex-col gap-2 border-b pb-4 last:border-b-0 last:pb-0"
              >
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className={item.voided_at ? 'text-ink-soft line-through' : 'text-ink'}>
                    Up to {dayLabel(item.up_to_date)}
                  </span>
                  {item.voided_at ? <Badge tone="muted">Cancelled</Badge> : null}
                </div>
                <p className="text-ink text-base">
                  Expected {money(item.expected_minor)}, counted {money(item.counted_minor)},
                  difference {formatSigned(item.difference_minor, code, units)}
                </p>
                <p className="text-ink-soft text-sm">
                  Taken out {money(item.taken_out_minor)}, left in the till{' '}
                  {money(item.next_float_minor)}
                </p>
                {item.note ? <p className="text-ink-soft text-sm">{item.note}</p> : null}
                {item.void_reason ? (
                  <p className="text-ink-soft text-sm">Cancelled because: {item.void_reason}</p>
                ) : null}
                {item.id === latestId ? (
                  <form action={voidCashUpAction} className="flex flex-col gap-2 sm:flex-row">
                    <input type="hidden" name="cashUpId" value={item.id} />
                    <input type="hidden" name="slug" value={shop.slug} />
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
                      Cancel this cash up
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
