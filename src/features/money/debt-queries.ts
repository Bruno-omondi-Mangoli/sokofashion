import 'server-only';
import type { SupabaseClient } from '@supabase/supabase-js';
import { debtBookSchema, type DebtBook } from './debt-schemas';

/* The open debts of a shop. A refusal or a bad answer gives null, and only the code is logged. */
export async function getDebtBook(
  supabase: SupabaseClient,
  shopId: string,
): Promise<DebtBook | null> {
  const { data, error } = await supabase.rpc('get_debts', { target_shop_id: shopId });
  if (error) {
    console.error('get_debts failed', error.code);
    return null;
  }
  const parsed = debtBookSchema.safeParse(data);
  if (!parsed.success) {
    console.error('get_debts returned an unexpected shape');
    return null;
  }
  return parsed.data;
}
