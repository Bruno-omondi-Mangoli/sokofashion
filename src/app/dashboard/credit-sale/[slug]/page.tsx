import type { Metadata } from 'next';
import { notFound, redirect } from 'next/navigation';
import { z } from 'zod';
import { Alert } from '@/components/ui/alert';
import { AppShell } from '@/components/ui/app-shell';
import { buttonClasses } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { signOutAction } from '@/features/auth/actions';
import { formatMoney } from '@/features/catalogue/money';
import { addCreditSaleAction } from '@/features/money/debt-actions';
import { debtProblemMessage } from '@/features/money/debt-errors';
import { getDebtBook } from '@/features/money/debt-queries';
import { getSellableVariants } from '@/features/money/queries';
import type { SellableVariant } from '@/features/money/schemas';
import { findMemberShop } from '@/features/shops/access';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { createSupabaseServerClient } from '@/lib/supabase/server';

export const metadata: Metadata = { title: 'Credit sale' };

type CreditSalePageProps = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ saved?: string; problem?: string }>;
};

const currencyRowSchema = z.object({ currency_code: z.string() });

const fieldClass =
  'bg-paper text-ink border-line min-h-12 w-full rounded-lg border px-4 text-base font-normal';

export default async function CreditSalePage({ params, searchParams }: CreditSalePageProps) {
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
  const limit = book?.credit_limit_minor ?? 0;

  const variants = limit > 0 ? await getSellableVariants(supabase, shop.id) : [];
  const groups = new Map<string, SellableVariant[]>();
  for (const variant of variants) {
    const list = groups.get(variant.product_name) ?? [];
    list.push(variant);
    groups.set(variant.product_name, list);
  }
  const message = debtProblemMessage(problem);

  return (
    <AppShell
      title="Credit sale"
      userEmail={found.user.email}
      signOut={signOutAction}
      backHref="/dashboard"
      backLabel="Back to your shops"
    >
      {saved ? <Alert tone="success">Credit sale saved. The stock was reduced.</Alert> : null}
      {message ? <Alert tone="error">{message}</Alert> : null}

      <Card>
        <h2 className="font-display text-title text-ink">{shop.name}</h2>
        <p className="text-ink-soft text-base">
          Use this when a customer takes goods now and pays the rest later. Type their name and
          phone number, how much they paid now and when they promise to finish paying. The stock
          goes down now and the price comes from your price list.
        </p>
        {limit > 0 ? (
          <p className="text-ink-soft text-sm">
            One customer may owe at most {money(limit)} in total. The owner sets this on the Debts
            page.
          </p>
        ) : null}
      </Card>

      {limit === 0 ? (
        <Card>
          <p className="text-ink text-base">
            Credit sales are switched off. The owner must set a limit on the Debts page first.
          </p>
        </Card>
      ) : variants.length === 0 ? (
        <Card>
          <p className="text-ink-soft text-base">There are no items to sell yet.</p>
        </Card>
      ) : (
        <form action={addCreditSaleAction} className="flex flex-col gap-4">
          <input type="hidden" name="shopId" value={shop.id} />
          <input type="hidden" name="slug" value={shop.slug} />

          {[...groups.entries()].map(([name, list]) => (
            <Card key={name}>
              <h3 className="font-display text-ink text-lg">{name}</h3>
              <ul className="flex flex-col gap-3">
                {list.map((variant) => (
                  <li key={variant.variant_id} className="flex items-center justify-between gap-3">
                    <label
                      htmlFor={`qty_${variant.variant_id}`}
                      className="text-ink flex flex-1 flex-col text-base"
                    >
                      <span>{variant.label}</span>
                      <span className="text-ink-soft text-sm">
                        {money(variant.unit_price_minor)}, in stock: {variant.on_hand}
                      </span>
                    </label>
                    <input
                      id={`qty_${variant.variant_id}`}
                      name={`qty_${variant.variant_id}`}
                      type="number"
                      inputMode="numeric"
                      min={0}
                      max={Math.min(50, Math.max(variant.on_hand, 0))}
                      defaultValue={0}
                      disabled={variant.on_hand <= 0}
                      className={`${fieldClass} w-24`}
                    />
                  </li>
                ))}
              </ul>
            </Card>
          ))}

          <Card>
            <h3 className="font-display text-ink text-lg">Customer</h3>
            <label className="flex flex-col gap-1 text-base font-semibold">
              Customer name
              <input
                name="name"
                type="text"
                required
                minLength={2}
                maxLength={60}
                className={fieldClass}
              />
            </label>
            <label className="flex flex-col gap-1 text-base font-semibold">
              Customer phone number
              <input
                name="phone"
                type="tel"
                inputMode="tel"
                required
                maxLength={20}
                placeholder="0712345678"
                className={fieldClass}
              />
            </label>
            <label className="flex flex-col gap-1 text-base font-semibold">
              When will they finish paying?
              <select name="dueDays" className={fieldClass} defaultValue="14">
                <option value="7">In 7 days</option>
                <option value="14">In 14 days</option>
                <option value="30">In 30 days</option>
                <option value="60">In 60 days</option>
                <option value="90">In 90 days</option>
              </select>
            </label>
          </Card>

          <Card>
            <h3 className="font-display text-ink text-lg">Paid now</h3>
            <p className="text-ink-soft text-sm">
              Leave the amount empty if the customer paid nothing today. The rest becomes the debt.
            </p>
            <label className="flex flex-col gap-1 text-base font-semibold">
              Amount paid now ({code})
              <input
                name="paidNow"
                type="text"
                inputMode="decimal"
                maxLength={20}
                className={fieldClass}
              />
            </label>
            <label className="flex flex-col gap-1 text-base font-semibold">
              How did they pay it?
              <select name="method" className={fieldClass} defaultValue="cash">
                <option value="cash">Cash</option>
                <option value="mpesa">M-Pesa</option>
              </select>
            </label>
            <label className="flex flex-col gap-1 text-base font-semibold">
              Note (optional)
              <input name="note" type="text" maxLength={200} className={fieldClass} />
            </label>
            <p className="text-ink-soft text-sm">
              The owner sees every credit sale and every payment.
            </p>
            <button type="submit" className={buttonClasses('primary', 'w-full')}>
              Save credit sale
            </button>
          </Card>
        </form>
      )}
    </AppShell>
  );
}
