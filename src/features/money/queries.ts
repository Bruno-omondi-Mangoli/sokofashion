import 'server-only';
import type { SupabaseClient } from '@supabase/supabase-js';
import { z } from 'zod';
import {
  cashUpPreviewSchema,
  cashUpRowSchema,
  expenseRowSchema,
  quickSaleItemRowSchema,
  quickSaleRowSchema,
  sellableVariantSchema,
  summarySchema,
  type CashUpPreview,
  type CashUpRow,
  type DailySummary,
  type ExpenseRow,
  type QuickSaleView,
  type SellableVariant,
} from './schemas';

/* One day of money from the database function. A refusal or a bad answer gives null, and only the code is logged. */
export async function getDailySummary(
  supabase: SupabaseClient,
  shopId: string,
  day: string,
): Promise<DailySummary | null> {
  const { data, error } = await supabase.rpc('get_daily_summary', {
    target_shop_id: shopId,
    summary_date: day,
  });
  if (error) {
    console.error('get_daily_summary failed', error.code);
    return null;
  }
  const parsed = summarySchema.safeParse(data);
  if (!parsed.success) {
    console.error('get_daily_summary returned an unexpected shape');
    return null;
  }
  return parsed.data;
}

/* The expenses of one day, newest first. Row security hides staff pay from managers. */
export async function getDayExpenses(
  supabase: SupabaseClient,
  shopId: string,
  day: string,
): Promise<ExpenseRow[]> {
  const { data, error } = await supabase
    .from('expenses')
    .select(
      'id, category, amount_minor, spent_on, paid_from, note, created_at, voided_at, void_reason',
    )
    .eq('shop_id', shopId)
    .eq('spent_on', day)
    .order('created_at', { ascending: false })
    .limit(200);
  if (error) {
    console.error('reading expenses failed', error.code);
    return [];
  }
  const parsed = z.array(expenseRowSchema).safeParse(data);
  if (!parsed.success) {
    console.error('expenses had an unexpected shape');
    return [];
  }
  return parsed.data;
}

/* Items a team member may sell, with the list price and the stock on hand. */
export async function getSellableVariants(
  supabase: SupabaseClient,
  shopId: string,
): Promise<SellableVariant[]> {
  const { data, error } = await supabase.rpc('list_sellable_variants', {
    target_shop_id: shopId,
  });
  if (error) {
    console.error('list_sellable_variants failed', error.code);
    return [];
  }
  const parsed = z.array(sellableVariantSchema).safeParse(data);
  if (!parsed.success) {
    console.error('sellable variants had an unexpected shape');
    return [];
  }
  return parsed.data;
}

/* The quick sales of one day with their items, newest first. Row security decides who sees which. */
export async function getDayQuickSales(
  supabase: SupabaseClient,
  shopId: string,
  day: string,
): Promise<QuickSaleView[]> {
  const { data, error } = await supabase
    .from('quick_sales')
    .select(
      'id, method, list_total_minor, received_minor, note, created_at, voided_at, void_reason',
    )
    .eq('shop_id', shopId)
    .eq('sale_date', day)
    .order('created_at', { ascending: false })
    .limit(200);
  if (error) {
    console.error('reading quick sales failed', error.code);
    return [];
  }
  const sales = z.array(quickSaleRowSchema).safeParse(data);
  if (!sales.success) {
    console.error('quick sales had an unexpected shape');
    return [];
  }
  if (sales.data.length === 0) {
    return [];
  }

  const { data: itemData, error: itemError } = await supabase
    .from('quick_sale_items')
    .select('quick_sale_id, product_name, variant_label, quantity')
    .eq('shop_id', shopId)
    .in(
      'quick_sale_id',
      sales.data.map((sale) => sale.id),
    );
  if (itemError) {
    console.error('reading quick sale items failed', itemError.code);
    return sales.data.map((sale) => ({ ...sale, items: [] }));
  }
  const items = z.array(quickSaleItemRowSchema).safeParse(itemData);
  const itemList = items.success ? items.data : [];
  return sales.data.map((sale) => ({
    ...sale,
    items: itemList.filter((item) => item.quick_sale_id === sale.id),
  }));
}

export type CashUpPreviewResult =
  { status: 'ok'; preview: CashUpPreview } | { status: 'counted' } | { status: 'error' };

/* The figures the owner sees before counting. SF020 means that day is already counted. */
export async function getCashUpPreview(
  supabase: SupabaseClient,
  shopId: string,
  day: string,
): Promise<CashUpPreviewResult> {
  const { data, error } = await supabase.rpc('get_cash_up_preview', {
    target_shop_id: shopId,
    cash_up_day: day,
  });
  if (error) {
    if (error.code === 'SF020') {
      return { status: 'counted' };
    }
    console.error('get_cash_up_preview failed', error.code);
    return { status: 'error' };
  }
  const parsed = cashUpPreviewSchema.safeParse(data);
  if (!parsed.success) {
    console.error('get_cash_up_preview returned an unexpected shape');
    return { status: 'error' };
  }
  return { status: 'ok', preview: parsed.data };
}

/* The last cash ups, newest first. Only the owner can read them. */
export async function getRecentCashUps(
  supabase: SupabaseClient,
  shopId: string,
): Promise<CashUpRow[]> {
  const { data, error } = await supabase
    .from('cash_ups')
    .select(
      'id, up_to_date, from_date, expected_minor, counted_minor, difference_minor, taken_out_minor, next_float_minor, note, created_at, voided_at, void_reason',
    )
    .eq('shop_id', shopId)
    .order('up_to_date', { ascending: false })
    .order('created_at', { ascending: false })
    .limit(8);
  if (error) {
    console.error('reading cash ups failed', error.code);
    return [];
  }
  const parsed = z.array(cashUpRowSchema).safeParse(data);
  if (!parsed.success) {
    console.error('cash ups had an unexpected shape');
    return [];
  }
  return parsed.data;
}
