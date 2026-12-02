import { z } from 'zod';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { EXPENSE_CATEGORIES, EXPENSE_SOURCES } from './categories';

const dayText = z.string().regex(/^\d{4}-\d{2}-\d{2}$/);

/* What the database function get_daily_summary answers */
export const summarySchema = z.object({
  date: z.string(),
  sales: z.object({
    orders_count: z.number().int().nonnegative(),
    mpesa_minor: z.number().int().nonnegative(),
    cash_minor: z.number().int().nonnegative(),
    total_minor: z.number().int().nonnegative(),
  }),
  expenses: z.object({
    total_minor: z.number().int().nonnegative(),
    cash_minor: z.number().int().nonnegative(),
    mpesa_minor: z.number().int().nonnegative(),
    by_category: z.array(
      z.object({
        category: z.enum(EXPENSE_CATEGORIES),
        total_minor: z.number().int().nonnegative(),
      }),
    ),
  }),
  net_minor: z.number().int(),
  includes_staff_pay: z.boolean(),
});

export type DailySummary = z.infer<typeof summarySchema>;

export const expenseRowSchema = z.object({
  id: z.string(),
  category: z.enum(EXPENSE_CATEGORIES),
  amount_minor: z.number().int().positive(),
  spent_on: z.string(),
  paid_from: z.enum(EXPENSE_SOURCES),
  note: z.string().nullable(),
  created_at: z.string(),
  voided_at: z.string().nullable(),
  void_reason: z.string().nullable(),
});

export type ExpenseRow = z.infer<typeof expenseRowSchema>;

/* What the browser may send when adding an expense. The shop currency and the user come from the server. */
export const addExpenseInputSchema = z.object({
  shopId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  category: z.enum(EXPENSE_CATEGORIES),
  amount: z.string().max(20),
  date: dayText,
  source: z.enum(EXPENSE_SOURCES),
  note: z.string().max(400),
});

export const voidInputSchema = z.object({
  expenseId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  date: dayText,
  reason: z.string().max(400),
});
