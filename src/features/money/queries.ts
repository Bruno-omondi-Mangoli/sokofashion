import 'server-only';
import type { SupabaseClient } from '@supabase/supabase-js';
import { z } from 'zod';
import { expenseRowSchema, summarySchema, type DailySummary, type ExpenseRow } from './schemas';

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
