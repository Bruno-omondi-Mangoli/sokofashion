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
import { dayLabel } from '@/features/money/dates';
import {
  addDebtPaymentAction,
  setCreditLimitAction,
  voidCreditSaleAction,
  voidDebtPaymentAction,
  writeOffCreditSaleAction,
} from '@/features/money/debt-actions';
import { debtProblemMessage } from '@/features/money/debt-errors';
import { getDebtBook } from '@/features/money/debt-queries';
import { findMemberShop } from '@/features/shops/access';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { createSupabaseServerClient } from '@/lib/supabase/server';

export const metadata: Metadata = { title: 'Debts' };

type DebtsPageProps = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ saved?: string; problem?: string }>;
};

const currencyRowSchema = z.object({ currency_code: z.string() });

const fieldClass =
  'bg-paper text-ink border-line min-h-12 w-full rounded-lg border px-4 text-base font-normal';

/* The phone comes from the database, but it is checked again before it goes into a link */
function whatsappLink(phone: string, text: string): string | null {
  return /^254\d{9}$/.test(phone)
    ? `https://wa.me/${phone}?text=${encodeURIComponent(text)}`
    : null;
}

export default async function DebtsPage({ params, searchParams }: DebtsPageProps) {
  const { slug } = await params;
  const { saved, problem } = await searchParams;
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
  const isOwner = shop.role === 'owner';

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

  const book = await getDebtBook(supabase, shop.id);
  const message = debtProblemMessage(problem);

  return (
    <AppShell
      title="Debts"
      userEmail={found.user.email}
      signOut={signOutAction}
      backHref="/dashboard"
      backLabel="Back to your shops"
    >
      {saved ? <Alert tone="success">Saved.</Alert> : null}
      {message ? <Alert tone="error">{message}</Alert> : null}
      {book === null ? (
        <Alert tone="error">The debts could not be loaded. Please try again.</Alert>
      ) : null}

      <Card>
        <h2 className="font-display text-title text-ink">{shop.name}</h2>
        {book ? (
          <p className="text-ink text-base">
            {book.credit_limit_minor === 0
              ? 'Credit sales are switched off.'
              : `One customer may owe at most ${money(book.credit_limit_minor)} in total.`}
          </p>
        ) : null}
        {isOwner ? (
          <form
            action={setCreditLimitAction}
            className="flex flex-col gap-3 sm:flex-row sm:items-end"
          >
            <input type="hidden" name="shopId" value={shop.id} />
            <input type="hidden" name="slug" value={shop.slug} />
            <label className="flex flex-1 flex-col gap-1 text-base font-semibold">
              Most one customer may owe ({code}). Type 0 to switch credit sales off.
              <input
                name="limit"
                type="text"
                inputMode="decimal"
                required
                maxLength={20}
                className={fieldClass}
              />
            </label>
            <button type="submit" className={buttonClasses('secondary', 'w-full sm:w-auto')}>
              Save limit
            </button>
          </form>
        ) : null}
      </Card>

      {book && book.debts.length === 0 ? (
        <Card>
          <p className="text-ink-soft text-base">Nobody owes the shop anything right now.</p>
        </Card>
      ) : null}

      {book?.debts.map((debt) => {
        const wa = debt.customer_phone
          ? whatsappLink(
              debt.customer_phone,
              `Hello ${debt.customer_name}, this is a reminder from ${shop.name}. Your balance is ${money(debt.balance_minor)}, due on ${dayLabel(debt.due_date)}. Thank you.`,
            )
          : null;
        return (
          <Card key={debt.id}>
            <div className="flex flex-wrap items-center justify-between gap-2">
              <h3 className="font-display text-ink text-lg">{debt.customer_name}</h3>
              {debt.overdue ? <Badge tone="muted">Overdue</Badge> : null}
            </div>
            <p className="text-ink text-base">
              Owes {money(debt.balance_minor)} of {money(debt.list_total_minor)}, paid{' '}
              {money(debt.paid_minor)}
            </p>
            <p className="text-ink-soft text-sm">
              Bought on {dayLabel(debt.sale_date)}, due on {dayLabel(debt.due_date)}
            </p>
            <p className="text-ink-soft text-sm">
              {debt.items
                .map((item) => `${item.product_name} ${item.variant_label} x${item.quantity}`)
                .join(', ')}
            </p>

            {debt.customer_phone ? (
              <div className="flex flex-col gap-2 sm:flex-row">
                <a
                  href={`tel:+${debt.customer_phone}`}
                  className={buttonClasses('secondary', 'w-full sm:w-auto')}
                >
                  Call
                </a>
                {wa ? (
                  <a
                    href={wa}
                    target="_blank"
                    rel="noopener noreferrer"
                    className={buttonClasses('secondary', 'w-full sm:w-auto')}
                  >
                    WhatsApp reminder
                  </a>
                ) : null}
              </div>
            ) : null}

            <form action={addDebtPaymentAction} className="flex flex-col gap-3">
              <input type="hidden" name="creditSaleId" value={debt.id} />
              <input type="hidden" name="slug" value={shop.slug} />
              <label className="flex flex-col gap-1 text-base font-semibold">
                Payment received ({code})
                <input
                  name="amount"
                  type="text"
                  inputMode="decimal"
                  required
                  maxLength={20}
                  className={fieldClass}
                />
              </label>
              <label className="flex flex-col gap-1 text-base font-semibold">
                How did they pay?
                <select name="method" className={fieldClass} defaultValue="cash">
                  <option value="cash">Cash</option>
                  <option value="mpesa">M-Pesa</option>
                </select>
              </label>
              <button type="submit" className={buttonClasses('primary', 'w-full')}>
                Record payment
              </button>
            </form>

            {isOwner ? (
              <>
                {debt.payments.length > 0 ? (
                  <ul className="flex flex-col gap-3">
                    {debt.payments.map((payment) => (
                      <li key={payment.id} className="flex flex-col gap-2">
                        <p
                          className={
                            payment.reversed
                              ? 'text-ink-soft text-sm line-through'
                              : 'text-ink text-sm'
                          }
                        >
                          {money(payment.amount_minor)} by{' '}
                          {payment.method === 'mpesa' ? 'M-Pesa' : 'cash'} on{' '}
                          {dayLabel(payment.pay_date)}
                        </p>
                        {payment.reversed ? (
                          <Badge tone="muted">Reversed</Badge>
                        ) : (
                          <form
                            action={voidDebtPaymentAction}
                            className="flex flex-col gap-2 sm:flex-row"
                          >
                            <input type="hidden" name="paymentId" value={payment.id} />
                            <input type="hidden" name="slug" value={shop.slug} />
                            <input
                              name="reason"
                              type="text"
                              required
                              minLength={3}
                              maxLength={200}
                              placeholder="Why reverse it?"
                              className={fieldClass}
                            />
                            <button
                              type="submit"
                              className={buttonClasses('secondary', 'w-full sm:w-auto')}
                            >
                              Reverse payment
                            </button>
                          </form>
                        )}
                      </li>
                    ))}
                  </ul>
                ) : null}

                <form action={writeOffCreditSaleAction} className="flex flex-col gap-2 sm:flex-row">
                  <input type="hidden" name="creditSaleId" value={debt.id} />
                  <input type="hidden" name="slug" value={shop.slug} />
                  <input
                    name="reason"
                    type="text"
                    required
                    minLength={3}
                    maxLength={200}
                    placeholder="Why write off the rest?"
                    className={fieldClass}
                  />
                  <button type="submit" className={buttonClasses('secondary', 'w-full sm:w-auto')}>
                    Write off
                  </button>
                </form>

                <form action={voidCreditSaleAction} className="flex flex-col gap-2 sm:flex-row">
                  <input type="hidden" name="creditSaleId" value={debt.id} />
                  <input type="hidden" name="slug" value={shop.slug} />
                  <input
                    name="reason"
                    type="text"
                    required
                    minLength={3}
                    maxLength={200}
                    placeholder="Why cancel the whole sale?"
                    className={fieldClass}
                  />
                  <button type="submit" className={buttonClasses('secondary', 'w-full sm:w-auto')}>
                    Cancel sale
                  </button>
                </form>
                <p className="text-ink-soft text-xs">
                  Cancelling gives the stock back and is only possible when the sale has no
                  payments. Writing off keeps the stock gone.
                </p>
              </>
            ) : null}
          </Card>
        );
      })}
    </AppShell>
  );
}
