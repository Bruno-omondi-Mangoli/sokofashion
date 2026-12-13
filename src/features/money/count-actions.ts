'use server';

import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { z } from 'zod';
import { toMinorUnits } from '@/features/catalogue/money';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { createSupabaseServerClient } from '@/lib/supabase/server';
import { closingCountProblem } from './count-errors';
import { closingCountInputSchema } from './count-schemas';
import { parseCountLines } from './lines';

const currencyRowSchema = z.object({ currency_code: z.string() });

/*
 * Saves a closing count. This only asks. submit_closing_count checks the team,
 * works out the expected cash, M-Pesa and stock, and keeps them frozen. Nothing is shown back.
 */
export async function submitClosingCountAction(formData: FormData): Promise<void> {
  const parsed = closingCountInputSchema.safeParse({
    shopId: formData.get('shopId'),
    slug: formData.get('slug'),
    counted: String(formData.get('counted') ?? ''),
    mpesa: String(formData.get('mpesa') ?? ''),
    note: String(formData.get('note') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { shopId, slug, counted, mpesa, note } = parsed.data;
  const base = `/dashboard/closing-count/${slug}`;

  const lines = parseCountLines(formData);
  if (!lines.ok) {
    redirect(`${base}?problem=${lines.problem}`);
  }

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
  const cashMinor = toMinorUnits(counted, units);
  if (cashMinor === null) {
    redirect(`${base}?problem=amountformat`);
  }
  const mpesaMinor = toMinorUnits(mpesa, units);
  if (mpesaMinor === null) {
    redirect(`${base}?problem=mpesaformat`);
  }

  const { error } = await supabase.rpc('submit_closing_count', {
    target_shop_id: shopId,
    cash_counted_minor: cashMinor,
    mpesa_counted_minor: mpesaMinor,
    item_list: lines.lines,
    count_note: note,
  });
  if (error) {
    console.error('submit_closing_count failed', error.code);
    redirect(`${base}?problem=${closingCountProblem(error.code)}`);
  }

  revalidatePath(`/dashboard/cash-up/${slug}`);
  redirect(`${base}?saved=1`);
}
