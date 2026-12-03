'use server';

import type { SupabaseClient } from '@supabase/supabase-js';
import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { z } from 'zod';
import { toMinorUnits } from '@/features/catalogue/money';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { createSupabaseServerClient } from '@/lib/supabase/server';
import {
  cashUpProblem,
  expenseProblem,
  quickSaleProblem,
  voidCashUpProblem,
  voidProblem,
} from './errors';
import { parseSaleLines } from './lines';
import {
  addExpenseInputSchema,
  addQuickSaleInputSchema,
  confirmCashUpInputSchema,
  voidCashUpInputSchema,
  voidInputSchema,
  voidQuickSaleInputSchema,
} from './schemas';

const currencyRowSchema = z.object({ currency_code: z.string() });

async function shopMinorUnits(supabase: SupabaseClient, shopId: string): Promise<number | null> {
  const { data } = await supabase
    .from('shops')
    .select('currency_code')
    .eq('id', shopId)
    .maybeSingle();
  const shop = currencyRowSchema.safeParse(data);
  if (!shop.success) {
    return null;
  }
  return getCurrencyMinorUnits(shop.data.currency_code);
}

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

  const units = await shopMinorUnits(supabase, shopId);
  if (units === null) {
    redirect(`${base}&problem=denied`);
  }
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

/*
 * Records a walk in sale. The browser sends variant ids and quantities and what was received.
 * add_quick_sale works out the list price, takes the stock and decides everything else.
 */
export async function addQuickSaleAction(formData: FormData): Promise<void> {
  const parsed = addQuickSaleInputSchema.safeParse({
    shopId: formData.get('shopId'),
    slug: formData.get('slug'),
    method: formData.get('method'),
    received: String(formData.get('received') ?? ''),
    note: String(formData.get('note') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { shopId, slug, method, received, note } = parsed.data;
  const base = `/dashboard/quick-sale/${slug}`;

  const lines = parseSaleLines(formData);
  if (!lines.ok) {
    redirect(`${base}?problem=${lines.problem}`);
  }

  const supabase = await createSupabaseServerClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    redirect('/login');
  }

  const units = await shopMinorUnits(supabase, shopId);
  if (units === null) {
    redirect(`${base}?problem=denied`);
  }
  const minor = toMinorUnits(received, units);
  if (minor === null || minor === 0) {
    redirect(`${base}?problem=amountformat`);
  }

  const { error } = await supabase.rpc('add_quick_sale', {
    target_shop_id: shopId,
    item_list: lines.lines,
    sale_method: method,
    received_amount_minor: minor,
    sale_note: note,
  });
  if (error) {
    console.error('add_quick_sale failed', error.code);
    redirect(`${base}?problem=${quickSaleProblem(error.code)}`);
  }

  revalidatePath(`/dashboard/quick-sale/${slug}`);
  revalidatePath(`/dashboard/money/${slug}`);
  redirect(`${base}?saved=1`);
}

/* Cancels a quick sale and gives the stock back. Only the owner may, and a counted cash day refuses. */
export async function voidQuickSaleAction(formData: FormData): Promise<void> {
  const parsed = voidQuickSaleInputSchema.safeParse({
    quickSaleId: formData.get('quickSaleId'),
    slug: formData.get('slug'),
    date: formData.get('date'),
    reason: String(formData.get('reason') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { quickSaleId, slug, date, reason } = parsed.data;
  const base = `/dashboard/money/${slug}?date=${date}`;

  const supabase = await createSupabaseServerClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    redirect('/login');
  }

  const { error } = await supabase.rpc('void_quick_sale', {
    target_quick_sale_id: quickSaleId,
    void_note: reason,
  });
  if (error) {
    console.error('void_quick_sale failed', error.code);
    redirect(`${base}&problem=${voidProblem(error.code)}`);
  }

  revalidatePath(`/dashboard/money/${slug}`);
  redirect(`${base}&saved=1`);
}

/* Confirms a cash up. The database works out the expected cash. The owner only types what was counted. */
export async function confirmCashUpAction(formData: FormData): Promise<void> {
  const parsed = confirmCashUpInputSchema.safeParse({
    shopId: formData.get('shopId'),
    slug: formData.get('slug'),
    day: formData.get('day'),
    counted: String(formData.get('counted') ?? ''),
    takenOut: String(formData.get('takenOut') ?? ''),
    openingFloat: String(formData.get('openingFloat') ?? ''),
    note: String(formData.get('note') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { shopId, slug, day, counted, takenOut, openingFloat, note } = parsed.data;
  const base = `/dashboard/cash-up/${slug}?date=${day}`;

  const supabase = await createSupabaseServerClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    redirect('/login');
  }

  const units = await shopMinorUnits(supabase, shopId);
  if (units === null) {
    redirect(`${base}&problem=ownerdenied`);
  }
  const countedMinor = toMinorUnits(counted, units);
  const takenOutMinor = takenOut.trim() === '' ? 0 : toMinorUnits(takenOut, units);
  const floatMinor = openingFloat.trim() === '' ? null : toMinorUnits(openingFloat, units);
  if (
    countedMinor === null ||
    takenOutMinor === null ||
    (openingFloat.trim() !== '' && floatMinor === null)
  ) {
    redirect(`${base}&problem=amountformat`);
  }

  const { error } = await supabase.rpc('confirm_cash_up', {
    target_shop_id: shopId,
    cash_up_day: day,
    new_counted_minor: countedMinor,
    new_taken_out_minor: takenOutMinor,
    difference_note: note,
    typed_float_minor: floatMinor,
  });
  if (error) {
    console.error('confirm_cash_up failed', error.code);
    redirect(`${base}&problem=${cashUpProblem(error.code)}`);
  }

  revalidatePath(`/dashboard/cash-up/${slug}`);
  revalidatePath(`/dashboard/money/${slug}`);
  redirect(`/dashboard/cash-up/${slug}?saved=1`);
}

/* Cancels the latest cash up with a reason, which reopens its days for cash writes. */
export async function voidCashUpAction(formData: FormData): Promise<void> {
  const parsed = voidCashUpInputSchema.safeParse({
    cashUpId: formData.get('cashUpId'),
    slug: formData.get('slug'),
    reason: String(formData.get('reason') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { cashUpId, slug, reason } = parsed.data;
  const base = `/dashboard/cash-up/${slug}`;

  const supabase = await createSupabaseServerClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    redirect('/login');
  }

  const { error } = await supabase.rpc('void_cash_up', {
    target_cash_up_id: cashUpId,
    void_note: reason,
  });
  if (error) {
    console.error('void_cash_up failed', error.code);
    redirect(`${base}?problem=${voidCashUpProblem(error.code)}`);
  }

  revalidatePath(base);
  revalidatePath(`/dashboard/money/${slug}`);
  redirect(`${base}?saved=1`);
}
