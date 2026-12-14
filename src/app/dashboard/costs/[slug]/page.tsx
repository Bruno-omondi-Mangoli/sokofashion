import type { Metadata } from 'next';
import { notFound, redirect } from 'next/navigation';
import { z } from 'zod';
import { Alert } from '@/components/ui/alert';
import { AppShell } from '@/components/ui/app-shell';
import { buttonClasses } from '@/components/ui/button';
import { Card } from '@/components/ui/card';
import { signOutAction } from '@/features/auth/actions';
import { statusLabels } from '@/features/catalogue/types';
import { formatMoney } from '@/features/catalogue/money';
import { setProductCostAction } from '@/features/money/cost-actions';
import { costProblemMessage } from '@/features/money/cost-errors';
import { getProductCosts } from '@/features/money/cost-queries';
import { MAX_DAYS_BACK, addDays, dayLabel, nairobiToday } from '@/features/money/dates';
import { formatSigned } from '@/features/money/format';
import { monthStartOf } from '@/features/money/months';
import { findMemberShop } from '@/features/shops/access';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { createSupabaseServerClient } from '@/lib/supabase/server';

export const metadata: Metadata = { title: 'Product costs' };

type CostsPageProps = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ saved?: string; problem?: string }>;
};

const currencyRowSchema = z.object({ currency_code: z.string() });

const fieldClass =
  'bg-paper text-ink border-line min-h-12 w-full rounded-lg border px-4 text-base font-normal';

export default async function CostsPage({ params, searchParams }: CostsPageProps) {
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

  const shell = {
    title: 'Product costs',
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
          <p className="text-ink-soft text-base">Only the owner can see and change costs.</p>
        </Card>
      </AppShell>
    );
  }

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

  const items = await getProductCosts(supabase, shop.id);
  const missing = items.filter((item) => item.cost_minor === null).length;
  const today = nairobiToday();
  const monthStart = monthStartOf(today);
  const earliest = addDays(today, -MAX_DAYS_BACK);
  const message = costProblemMessage(problem);

  return (
    <AppShell {...shell}>
      {saved ? <Alert tone="success">Cost saved.</Alert> : null}
      {message ? <Alert tone="error">{message}</Alert> : null}

      <Card>
        <h2 className="font-display text-title text-ink">{shop.name}</h2>
        <p className="text-ink-soft text-base">
          Type what each item costs you to buy. Only you can see this. The monthly report uses it to
          work out your estimated profit. A new cost applies from the date you choose, so older
          sales keep the cost that was true then.
        </p>
        <p className="text-ink-soft text-sm">
          The cost is the one in effect on the day of each sale. It is not an exact stock value, so
          if you bought the same item at two prices, change the cost on the day the new price
          starts.
        </p>
        {missing > 0 ? (
          <Alert tone="info">
            {missing} {missing === 1 ? 'item has' : 'items have'} no cost yet. Until you add one,
            the report counts it as costing nothing and the profit looks too high.
          </Alert>
        ) : null}
      </Card>

      {items.length === 0 ? (
        <Card>
          <p className="text-ink-soft text-base">You have no products yet.</p>
        </Card>
      ) : null}

      {items.map((item) => (
        <Card key={item.product_id}>
          <h3 className="font-display text-ink text-lg">{item.name}</h3>
          <p className="text-ink-soft text-sm">
            {statusLabels[item.status]}, price {money(item.price_minor)}
          </p>
          {item.cost_minor === null ? (
            <p className="text-ink text-base">No cost yet.</p>
          ) : (
            <p className="text-ink text-base">
              Cost {money(item.cost_minor)}
              {item.cost_from ? `, from ${dayLabel(item.cost_from)}` : ''}. Profit per item{' '}
              {formatSigned(item.price_minor - item.cost_minor, code, units)}.
            </p>
          )}
          <form action={setProductCostAction} className="flex flex-col gap-3">
            <input type="hidden" name="shopId" value={shop.id} />
            <input type="hidden" name="slug" value={shop.slug} />
            <input type="hidden" name="productId" value={item.product_id} />
            <label className="flex flex-col gap-1 text-base font-semibold">
              {item.cost_minor === null ? 'Cost' : 'New cost'} ({code})
              <input
                name="cost"
                type="text"
                inputMode="decimal"
                required
                maxLength={20}
                className={fieldClass}
              />
            </label>
            <label className="flex flex-col gap-1 text-base font-semibold">
              Applies from
              <input
                name="from"
                type="date"
                required
                defaultValue={item.cost_minor === null ? monthStart : today}
                min={earliest}
                max={today}
                className={fieldClass}
              />
            </label>
            <button type="submit" className={buttonClasses('secondary', 'w-full sm:w-auto')}>
              Save cost
            </button>
          </form>
        </Card>
      ))}
    </AppShell>
  );
}
