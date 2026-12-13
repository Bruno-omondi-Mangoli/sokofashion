'use server';

import type { SupabaseClient } from '@supabase/supabase-js';
import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { z } from 'zod';
import { toMinorUnits } from '@/features/catalogue/money';
import { getCurrencyMinorUnits } from '@/features/storefront/queries';
import { createSupabaseServerClient } from '@/lib/supabase/server';
import { addDays, nairobiToday } from './dates';
import { creditLimitProblem, debtAdminProblem, debtProblem } from './debt-errors';
import {
  addCreditSaleInputSchema,
  addDebtPaymentInputSchema,
  creditLimitInputSchema,
  debtReasonInputSchema,
  voidDebtPaymentInputSchema,
} from './debt-schemas';
import { parseSaleLines } from './lines';

const currencyRowSchema = z.object({ currency_code: z.string() });

async function signedInClient(): Promise<SupabaseClient> {
  const supabase = await createSupabaseServerClient();
  const { data } = await supabase.auth.getUser();
  if (!data.user) {
    redirect('/login');
  }
  return supabase;
}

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
 * Records a credit sale. The browser sends variant ids, quantities, the customer and what was paid now.
 * add_credit_sale works out the price, checks the credit limit, takes the stock and decides the rest.
 */
export async function addCreditSaleAction(formData: FormData): Promise<void> {
  const parsed = addCreditSaleInputSchema.safeParse({
    shopId: formData.get('shopId'),
    slug: formData.get('slug'),
    name: String(formData.get('name') ?? ''),
    phone: String(formData.get('phone') ?? ''),
    dueDays: formData.get('dueDays'),
    paidNow: String(formData.get('paidNow') ?? ''),
    method: formData.get('method'),
    note: String(formData.get('note') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { shopId, slug, name, phone, dueDays, paidNow, method, note } = parsed.data;
  const base = `/dashboard/credit-sale/${slug}`;

  const lines = parseSaleLines(formData);
  if (!lines.ok) {
    redirect(`${base}?problem=${lines.problem}`);
  }

  const supabase = await signedInClient();
  const units = await shopMinorUnits(supabase, shopId);
  if (units === null) {
    redirect(`${base}?problem=denied`);
  }
  const paidMinor = paidNow.trim() === '' ? 0 : toMinorUnits(paidNow, units);
  if (paidMinor === null) {
    redirect(`${base}?problem=amountformat`);
  }

  const { error } = await supabase.rpc('add_credit_sale', {
    target_shop_id: shopId,
    item_list: lines.lines,
    new_customer_name: name,
    new_customer_phone: phone,
    new_due_date: addDays(nairobiToday(), Number(dueDays)),
    paid_now_minor: paidMinor,
    paid_now_method: paidMinor > 0 ? method : null,
    sale_note: note,
  });
  if (error) {
    console.error('add_credit_sale failed', error.code);
    redirect(`${base}?problem=${debtProblem(error.code)}`);
  }

  revalidatePath(`/dashboard/credit-sale/${slug}`);
  revalidatePath(`/dashboard/debts/${slug}`);
  redirect(`${base}?saved=1`);
}

/* Records a later payment on a debt. add_debt_payment refuses more than the balance. */
export async function addDebtPaymentAction(formData: FormData): Promise<void> {
  const parsed = addDebtPaymentInputSchema.safeParse({
    creditSaleId: formData.get('creditSaleId'),
    slug: formData.get('slug'),
    method: formData.get('method'),
    amount: String(formData.get('amount') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { creditSaleId, slug, method, amount } = parsed.data;
  const base = `/dashboard/debts/${slug}`;

  const supabase = await signedInClient();
  const { data: shopRow } = await supabase
    .from('shops')
    .select('currency_code')
    .eq('slug', slug)
    .maybeSingle();
  const shop = currencyRowSchema.safeParse(shopRow);
  if (!shop.success) {
    redirect(`${base}?problem=denied`);
  }
  const units = await getCurrencyMinorUnits(shop.data.currency_code);
  const minor = toMinorUnits(amount, units);
  if (minor === null || minor === 0) {
    redirect(`${base}?problem=amountformat`);
  }

  const { error } = await supabase.rpc('add_debt_payment', {
    target_credit_sale_id: creditSaleId,
    pay_method: method,
    pay_amount_minor: minor,
  });
  if (error) {
    console.error('add_debt_payment failed', error.code);
    redirect(`${base}?problem=${debtProblem(error.code)}`);
  }

  revalidatePath(base);
  redirect(`${base}?saved=1`);
}

/* Reverses a payment. Only the owner may, and a counted cash day refuses. */
export async function voidDebtPaymentAction(formData: FormData): Promise<void> {
  const parsed = voidDebtPaymentInputSchema.safeParse({
    paymentId: formData.get('paymentId'),
    slug: formData.get('slug'),
    reason: String(formData.get('reason') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { paymentId, slug, reason } = parsed.data;
  const base = `/dashboard/debts/${slug}`;

  const supabase = await signedInClient();
  const { error } = await supabase.rpc('void_debt_payment', {
    target_payment_id: paymentId,
    void_note: reason,
  });
  if (error) {
    console.error('void_debt_payment failed', error.code);
    redirect(`${base}?problem=${debtAdminProblem(error.code)}`);
  }

  revalidatePath(base);
  redirect(`${base}?saved=1`);
}

/* Cancels a credit sale that has no payments and gives the stock back. Only the owner may. */
export async function voidCreditSaleAction(formData: FormData): Promise<void> {
  const parsed = debtReasonInputSchema.safeParse({
    creditSaleId: formData.get('creditSaleId'),
    slug: formData.get('slug'),
    reason: String(formData.get('reason') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { creditSaleId, slug, reason } = parsed.data;
  const base = `/dashboard/debts/${slug}`;

  const supabase = await signedInClient();
  const { error } = await supabase.rpc('void_credit_sale', {
    target_credit_sale_id: creditSaleId,
    void_note: reason,
  });
  if (error) {
    console.error('void_credit_sale failed', error.code);
    redirect(`${base}?problem=${debtAdminProblem(error.code)}`);
  }

  revalidatePath(base);
  redirect(`${base}?saved=1`);
}

/* Writes off a debt the owner gives up on. The row stays, with who and why. */
export async function writeOffCreditSaleAction(formData: FormData): Promise<void> {
  const parsed = debtReasonInputSchema.safeParse({
    creditSaleId: formData.get('creditSaleId'),
    slug: formData.get('slug'),
    reason: String(formData.get('reason') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { creditSaleId, slug, reason } = parsed.data;
  const base = `/dashboard/debts/${slug}`;

  const supabase = await signedInClient();
  const { error } = await supabase.rpc('write_off_credit_sale', {
    target_credit_sale_id: creditSaleId,
    off_note: reason,
  });
  if (error) {
    console.error('write_off_credit_sale failed', error.code);
    redirect(`${base}?problem=${debtAdminProblem(error.code)}`);
  }

  revalidatePath(base);
  redirect(`${base}?saved=1`);
}

/* Sets the most one customer may owe. Zero switches credit sales off. Only the owner may. */
export async function setCreditLimitAction(formData: FormData): Promise<void> {
  const parsed = creditLimitInputSchema.safeParse({
    shopId: formData.get('shopId'),
    slug: formData.get('slug'),
    limit: String(formData.get('limit') ?? ''),
  });
  if (!parsed.success) {
    redirect('/dashboard');
  }
  const { shopId, slug, limit } = parsed.data;
  const base = `/dashboard/debts/${slug}`;

  const supabase = await signedInClient();
  const units = await shopMinorUnits(supabase, shopId);
  if (units === null) {
    redirect(`${base}?problem=denied`);
  }
  const minor = toMinorUnits(limit, units);
  if (minor === null) {
    redirect(`${base}?problem=limitinvalid`);
  }

  const { error } = await supabase.rpc('set_shop_credit_limit', {
    target_shop_id: shopId,
    new_limit_minor: minor,
  });
  if (error) {
    console.error('set_shop_credit_limit failed', error.code);
    redirect(`${base}?problem=${creditLimitProblem(error.code)}`);
  }

  revalidatePath(base);
  revalidatePath(`/dashboard/credit-sale/${slug}`);
  redirect(`${base}?saved=1`);
}
