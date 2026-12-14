import { z } from 'zod';
import { EXPENSE_CATEGORIES } from './categories';

const minor = z.number().int().nonnegative();
const signed = z.number().int();

/* What the database function get_month_report answers */
export const monthReportSchema = z.object({
  month_start: z.string(),
  month_end: z.string(),
  month_so_far: z.boolean(),
  includes_staff_pay: z.boolean(),
  orders: z.object({ count: minor, cash_minor: minor, mpesa_minor: minor }),
  quick_sales: z.object({
    count: minor,
    cash_minor: minor,
    mpesa_minor: minor,
    discount_minor: minor,
  }),
  /* Can be below zero when payments of earlier months are reversed */
  debt_payments: z.object({ cash_minor: signed, mpesa_minor: signed }),
  money_in: z.object({ cash_minor: signed, mpesa_minor: signed, total_minor: signed }),
  credit: z.object({
    sold_count: minor,
    sold_minor: minor,
    written_off_count: minor,
    written_off_minor: minor,
    owed_count: minor,
    owed_minor: minor,
    overdue_minor: minor,
  }),
  expenses: z.object({
    total_minor: minor,
    cash_minor: minor,
    mpesa_minor: minor,
    by_category: z.array(z.object({ category: z.enum(EXPENSE_CATEGORIES), total_minor: minor })),
  }),
  top_items: z.array(z.object({ product_name: z.string(), quantity: z.number().int().positive() })),
  net_minor: signed,
  /* Only the owner gets this. Managers get null. */
  profit: z
    .object({
      sales_earned_minor: signed,
      cogs_minor: minor,
      expenses_minor: minor,
      profit_minor: signed,
      missing_cost_units: minor,
      missing_cost_items: z.array(z.string()),
    })
    .nullable(),
});
export type MonthReport = z.infer<typeof monthReportSchema>;
