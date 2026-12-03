import type { Metadata } from 'next';
import { notFound, redirect } from 'next/navigation';
import { z } from 'zod';
import { Alert } from '@/components/ui/alert';
import { AppShell } from '@/components/ui/app-shell';
import { buttonClasses } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { signOutAction } from '@/features/auth/actions';
import { formatMoney } from '@/features/catalogue/money';
import { addQuickSaleAction } from '@/features/money/actions';
import { problemMessage } from '@/features/money/errors';
import { getSellableVariants } from '@/features/money/queries';
import type { SellableVariant } from '@/features/money/schemas';
import { findMemberShop } from '@/features/shops/access';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { createSupabaseServerClient } from '@/lib/supabase/server';

export const metadata: Metadata = { title: 'Quick sale' };

type QuickSalePageProps = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ saved?: string; problem?: string }>;
};

const currencyRowSchema = z.object({ currency_code: z.string() });

const fieldClass =
  'bg-paper text-ink border-line min-h-12 w-full rounded-lg border px-4 text-base font-normal';

export default async function QuickSalePage({ params, searchParams }: QuickSalePageProps) {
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

  const variants = await getSellableVariants(supabase, shop.id);
  const groups = new Map<string, SellableVariant[]>();
  for (const variant of variants) {
    const list = groups.get(variant.product_name) ?? [];
    list.push(variant);
    groups.set(variant.product_name, list);
  }
  const message = problemMessage(problem);

  return (
    <AppShell
      title="Quick sale"
      userEmail={found.user.email}
      signOut={signOutAction}
      backHref="/dashboard"
      backLabel="Back to your shops"
    >
      {saved ? <Alert tone="success">Sale saved. The stock was reduced.</Alert> : null}
      {message ? <Alert tone="error">{message}</Alert> : null}

      <Card>
        <h2 className="font-display text-title text-ink">{shop.name}</h2>
        <p className="text-ink-soft text-base">
          Use this for a customer who buys in the shop. Type how many of each item they bought. The
          stock goes down and the price comes from your price list.
        </p>
      </Card>

      {variants.length === 0 ? (
        <Card>
          <p className="text-ink-soft text-base">There are no items to sell yet.</p>
        </Card>
      ) : (
        <form action={addQuickSaleAction} className="flex flex-col gap-4">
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
            <h3 className="font-display text-ink text-lg">Payment</h3>
            <label className="flex flex-col gap-1 text-base font-semibold">
              How did they pay?
              <select name="method" className={fieldClass} defaultValue="cash">
                <option value="cash">Cash</option>
                <option value="mpesa">M-Pesa</option>
              </select>
            </label>
            <label className="flex flex-col gap-1 text-base font-semibold">
              Amount you received ({code})
              <input
                name="received"
                type="text"
                inputMode="decimal"
                required
                maxLength={20}
                className={fieldClass}
              />
            </label>
            <label className="flex flex-col gap-1 text-base font-semibold">
              Note (needed if you received less than the list price)
              <input name="note" type="text" maxLength={200} className={fieldClass} />
            </label>
            <p className="text-ink-soft text-sm">
              The owner sees every sale, and the difference when the price is lowered.
            </p>
            <button type="submit" className={buttonClasses('primary', 'w-full')}>
              Save sale
            </button>
          </Card>
        </form>
      )}
    </AppShell>
  );
}
