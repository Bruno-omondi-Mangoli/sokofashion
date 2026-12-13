import type { Metadata } from 'next';
import { notFound, redirect } from 'next/navigation';
import { z } from 'zod';
import { Alert } from '@/components/ui/alert';
import { AppShell } from '@/components/ui/app-shell';
import { buttonClasses } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { signOutAction } from '@/features/auth/actions';
import { submitClosingCountAction } from '@/features/money/count-actions';
import { countProblemMessage } from '@/features/money/count-errors';
import { getCountableProducts } from '@/features/money/count-queries';
import { findMemberShop } from '@/features/shops/access';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { createSupabaseServerClient } from '@/lib/supabase/server';

export const metadata: Metadata = { title: 'Closing count' };

type ClosingCountPageProps = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ saved?: string; problem?: string }>;
};

const currencyRowSchema = z.object({ currency_code: z.string() });

const fieldClass =
  'bg-paper text-ink border-line min-h-12 w-full rounded-lg border px-4 text-base font-normal';

export default async function ClosingCountPage({ params, searchParams }: ClosingCountPageProps) {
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

  const products = await getCountableProducts(supabase, shop.id);
  const message = countProblemMessage(problem);

  return (
    <AppShell
      title="Closing count"
      userEmail={found.user.email}
      signOut={signOutAction}
      backHref="/dashboard"
      backLabel="Back to your shops"
    >
      {saved ? <Alert tone="success">Your count was saved. Thank you.</Alert> : null}
      {message ? <Alert tone="error">{message}</Alert> : null}

      <Card>
        <h2 className="font-display text-title text-ink">{shop.name}</h2>
        <p className="text-ink-soft text-base">
          Do this when your shift ends. Count the cash in the till, check the M-Pesa total, then
          count how many of each item are in the shop, all colours and sizes together. Type exactly
          what you counted. The owner compares it with the sales.
        </p>
      </Card>

      <form action={submitClosingCountAction} className="flex flex-col gap-4">
        <input type="hidden" name="shopId" value={shop.id} />
        <input type="hidden" name="slug" value={shop.slug} />

        <Card>
          <h3 className="font-display text-ink text-lg">Cash</h3>
          <label className="flex flex-col gap-1 text-base font-semibold">
            Cash in the till ({currency.data.currency_code})
            <input
              name="counted"
              type="text"
              inputMode="decimal"
              required
              maxLength={20}
              className={fieldClass}
            />
          </label>
        </Card>

        <Card>
          <h3 className="font-display text-ink text-lg">M-Pesa</h3>
          <p className="text-ink-soft text-sm">
            Open the M-Pesa messages on the shop phone and add up all the money received today so
            far. Count Till, Paybill and Pochi la Biashara together. Type 0 if nothing came in.
          </p>
          <label className="flex flex-col gap-1 text-base font-semibold">
            M-Pesa received today so far ({currency.data.currency_code})
            <input
              name="mpesa"
              type="text"
              inputMode="decimal"
              required
              maxLength={20}
              className={fieldClass}
            />
          </label>
        </Card>

        <Card>
          <h3 className="font-display text-ink text-lg">Stock</h3>
          <p className="text-ink-soft text-sm">
            Leave a box empty only if you did not count that item. Type 0 if you counted and there
            are none.
          </p>
          {products.length === 0 ? (
            <p className="text-ink-soft text-base">There are no items yet.</p>
          ) : (
            <ul className="flex flex-col gap-3">
              {products.map((product) => (
                <li key={product.product_id} className="flex items-center justify-between gap-3">
                  <label
                    htmlFor={`count_${product.product_id}`}
                    className="text-ink flex-1 text-base"
                  >
                    {product.name}
                  </label>
                  <input
                    id={`count_${product.product_id}`}
                    name={`count_${product.product_id}`}
                    type="number"
                    inputMode="numeric"
                    min={0}
                    max={100000}
                    className={`${fieldClass} w-24`}
                  />
                </li>
              ))}
            </ul>
          )}
        </Card>

        <Card>
          <label className="flex flex-col gap-1 text-base font-semibold">
            Note (optional)
            <input name="note" type="text" maxLength={200} className={fieldClass} />
          </label>
          <button type="submit" className={buttonClasses('primary', 'w-full')}>
            Save my count
          </button>
        </Card>
      </form>
    </AppShell>
  );
}
