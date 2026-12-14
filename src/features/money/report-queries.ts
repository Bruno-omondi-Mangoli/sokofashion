import 'server-only';
import type { SupabaseClient } from '@supabase/supabase-js';
import { monthReportSchema, type MonthReport } from './report-schemas';

/* One month of money. A refusal or a bad answer gives null, and only the code is logged. */
export async function getMonthReport(
  supabase: SupabaseClient,
  shopId: string,
  monthStart: string,
): Promise<MonthReport | null> {
  const { data, error } = await supabase.rpc('get_month_report', {
    target_shop_id: shopId,
    month_start: monthStart,
  });
  if (error) {
    console.error('get_month_report failed', error.code);
    return null;
  }
  const parsed = monthReportSchema.safeParse(data);
  if (!parsed.success) {
    console.error('get_month_report returned an unexpected shape');
    return null;
  }
  return parsed.data;
}
