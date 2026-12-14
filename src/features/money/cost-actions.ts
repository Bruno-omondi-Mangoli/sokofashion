'use server';

import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { z } from 'zod';
import { toMinorUnits } from '@/features/catalogue/money';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { createSupabaseServerClient } from '@/lib/supabase/server';
import { costProblem } from './cost-errors';
import { setProductCostInputSchema } from './cost-schemas';

const currencyRowSchema = z.object({ currency_code: z.string() });

/*
 * Saves a product cost. This only asks. set_product_cost checks that the caller is the owner,
 * checks the date and the product, and keeps every earlier cost as history.
 */
export async function setProductCostAction(formData: FormData): Promise<void> {
  const parsed = setProductCostInputSchema.safeParse({
    shopId: formData.get('shopId'),
    slug: formData.get('slug'),
    productId: formData.get('productId'),
    cost: String(formData.get('cost') ?? ''),
    from: String(formData.get('from') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { shopId, slug, productId, cost, from } = parsed.data;
  const base = `/dashboard/costs/${slug}`;

  const supabase = await createSupabaseServerClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    redirect('/login');
  }

  const { data: shopRow } = await supabase
    .from('shops')
    .select('currency_code')
    .eq('id', shopId)
    .maybeSingle();
  const shop = currencyRowSchema.safeParse(shopRow);
  if (!shop.success) {
    redirect(`${base}?problem=denied`);
  }
  const units = await getCurrencyMinorUnits(shop.data.currency_code);
  const minor = toMinorUnits(cost, units);
  if (minor === null) {
    redirect(`${base}?problem=amountformat`);
  }

  const { error } = await supabase.rpc('set_product_cost', {
    target_shop_id: shopId,
    target_product_id: productId,
    new_cost_minor: minor,
    from_day: from,
  });
  if (error) {
    console.error('set_product_cost failed', error.code);
    redirect(`${base}?problem=${costProblem(error.code)}`);
  }

  revalidatePath(base);
  revalidatePath(`/dashboard/report/${slug}`);
  redirect(`${base}?saved=1`);
}
