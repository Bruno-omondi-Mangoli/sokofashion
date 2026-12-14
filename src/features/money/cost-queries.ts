import 'server-only';
import type { SupabaseClient } from '@supabase/supabase-js';
import { costListSchema, type CostList } from './cost-schemas';

/* The products with their current cost. Only the owner can read it. A refusal or a bad answer gives an empty list. */
export async function getProductCosts(supabase: SupabaseClient, shopId: string): Promise<CostList> {
  const { data, error } = await supabase.rpc('list_product_costs', { target_shop_id: shopId });
  if (error) {
    console.error('list_product_costs failed', error.code);
    return [];
  }
  const parsed = costListSchema.safeParse(data);
  if (!parsed.success) {
    console.error('list_product_costs returned an unexpected shape');
    return [];
  }
  return parsed.data;
}
