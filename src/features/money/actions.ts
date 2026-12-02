'use server';

import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { z } from 'zod';
import { toMinorUnits } from '@/features/catalogue/money';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { createSupabaseServerClient } from '@/lib/supabase/server';
import { expenseProblem, voidProblem } from './errors';
import { addExpenseInputSchema, voidInputSchema } from './schemas';

const currencyRowSchema = z.object({ currency_code: z.string() });

/*
 * Adds an expense. This only asks. add_expense decides who may add it, which
 * dates are allowed and whether staff pay is the owner only. Only codes are logged.
 */
export async function addExpenseAction(formData: FormData): Promise<void> {
  const parsed = addExpenseInputSchema.safeParse({
    shopId: formData.get('shopId'),
    slug: formData.get('slug'),
    category: formData.get('category'),
    amount: String(formData.get('amount') ?? ''),
    date: formData.get('date'),
    source: formData.get('source'),
    note: String(formData.get('note') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { shopId, slug, category, amount, date, source, note } = parsed.data;
  const base = `/dashboard/money/${slug}?date=${date}`;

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
    redirect(`${base}&problem=denied`);
  }

  const units = await getCurrencyMinorUnits(shop.data.currency_code);
  const minor = toMinorUnits(amount, units);
  if (minor === null || minor === 0) {
    redirect(`${base}&problem=amountformat`);
  }

  const { error } = await supabase.rpc('add_expense', {
    target_shop_id: shopId,
    new_category: category,
    new_amount_minor: minor,
    new_spent_on: date,
    new_source: source,
    new_note: note,
  });
  if (error) {
    console.error('add_expense failed', error.code);
    redirect(`${base}&problem=${expenseProblem(error.code)}`);
  }

  revalidatePath(`/dashboard/money/${slug}`);
  redirect(`${base}&saved=1`);
}

/* Cancels an expense with a reason. This only asks. void_expense decides, and only the owner may. */
export async function voidExpenseAction(formData: FormData): Promise<void> {
  const parsed = voidInputSchema.safeParse({
    expenseId: formData.get('expenseId'),
    slug: formData.get('slug'),
    date: formData.get('date'),
    reason: String(formData.get('reason') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { expenseId, slug, date, reason } = parsed.data;
  const base = `/dashboard/money/${slug}?date=${date}`;

  const supabase = await createSupabaseServerClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    redirect('/login');
  }

  const { error } = await supabase.rpc('void_expense', {
    target_expense_id: expenseId,
    void_note: reason,
  });
  if (error) {
    console.error('void_expense failed', error.code);
    redirect(`${base}&problem=${voidProblem(error.code)}`);
  }

  revalidatePath(`/dashboard/money/${slug}`);
  redirect(`${base}&saved=1`);
}
