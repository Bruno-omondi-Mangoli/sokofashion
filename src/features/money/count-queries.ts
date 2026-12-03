import 'server-only';
import type { SupabaseClient } from '@supabase/supabase-js';
import { z } from 'zod';
import {
  closingCountReportSchema,
  countableProductSchema,
  type ClosingCountReport,
  type CountableProduct,
} from './count-schemas';

/* Products a team member may count. No stock numbers come with them. */
export async function getCountableProducts(
  supabase: SupabaseClient,
  shopId: string,
): Promise<CountableProduct[]> {
  const { data, error } = await supabase.rpc('list_countable_products', {
    target_shop_id: shopId,
  });
  if (error) {
    console.error('list_countable_products failed', error.code);
    return [];
  }
  const parsed = z.array(countableProductSchema).safeParse(data);
  if (!parsed.success) {
    console.error('countable products had an unexpected shape');
    return [];
  }
  return parsed.data;
}

/* The owner's report of one day of counts. A refusal or a bad answer gives an empty list. */
export async function getClosingCountReport(
  supabase: SupabaseClient,
  shopId: string,
  day: string,
): Promise<ClosingCountReport> {
  const { data, error } = await supabase.rpc('get_closing_count_report', {
    target_shop_id: shopId,
    report_day: day,
  });
  if (error) {
    console.error('get_closing_count_report failed', error.code);
    return [];
  }
  const parsed = closingCountReportSchema.safeParse(data);
  if (!parsed.success) {
    console.error('closing count report had an unexpected shape');
    return [];
  }
  return parsed.data;
}
