import { z } from 'zod';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';
import { EXPENSE_CATEGORIES, EXPENSE_SOURCES } from './categories';

const dayText = z.string().regex(/^\d{4}-\d{2}-\d{2}$/);
const minor = z.number().int().nonnegative();

const quickTotalsSchema = z.object({
  count: minor,
  mpesa_minor: minor,
  cash_minor: minor,
  total_minor: minor,
  discount_minor: minor,
});

/* What the database function get_daily_summary answers */
export const summarySchema = z.object({
  date: z.string(),
  sales: z.object({
    orders_count: minor,
    mpesa_minor: minor,
    cash_minor: minor,
    total_minor: minor,
  }),
  quick_sales: quickTotalsSchema.default({
    count: 0,
    mpesa_minor: 0,
    cash_minor: 0,
    total_minor: 0,
    discount_minor: 0,
  }),
  expenses: z.object({
    total_minor: minor,
    cash_minor: minor,
    mpesa_minor: minor,
    by_category: z.array(
      z.object({
        category: z.enum(EXPENSE_CATEGORIES),
        total_minor: minor,
      }),
    ),
  }),
  net_minor: z.number().int(),
  includes_staff_pay: z.boolean(),
  day_closed: z.boolean().default(false),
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

export const sellableVariantSchema = z.object({
  variant_id: z.string().uuid(),
  product_name: z.string(),
  label: z.string(),
  unit_price_minor: z.number().int().nonnegative(),
  on_hand: z.number().int(),
});
export type SellableVariant = z.infer<typeof sellableVariantSchema>;

export const quickSaleRowSchema = z.object({
  id: z.string().uuid(),
  method: z.enum(['mpesa', 'cash']),
  list_total_minor: z.number().int().positive(),
  received_minor: z.number().int().positive(),
  note: z.string().nullable(),
  created_at: z.string(),
  voided_at: z.string().nullable(),
  void_reason: z.string().nullable(),
});

export const quickSaleItemRowSchema = z.object({
  quick_sale_id: z.string().uuid(),
  product_name: z.string(),
  variant_label: z.string(),
  quantity: z.number().int().positive(),
});

export type QuickSaleView = z.infer<typeof quickSaleRowSchema> & {
  items: z.infer<typeof quickSaleItemRowSchema>[];
};

export const cashUpPreviewSchema = z.object({
  from_date: z.string(),
  up_to_date: z.string(),
  first_cash_up: z.boolean(),
  opening_float_minor: minor,
  cash_orders_minor: minor,
  cash_quick_minor: minor,
  /* Can be below zero when a payment of an earlier day is reversed inside the period */
  cash_debt_minor: z.number().int().default(0),
  cash_expenses_minor: minor,
  discounts_minor: minor,
  quick_count: minor,
  expected_minor: z.number().int(),
});
export type CashUpPreview = z.infer<typeof cashUpPreviewSchema>;

export const cashUpRowSchema = z.object({
  id: z.string().uuid(),
  up_to_date: z.string(),
  from_date: z.string(),
  expected_minor: z.number().int(),
  counted_minor: minor,
  difference_minor: z.number().int(),
  taken_out_minor: minor,
  next_float_minor: minor,
  note: z.string().nullable(),
  created_at: z.string(),
  voided_at: z.string().nullable(),
  void_reason: z.string().nullable(),
});
export type CashUpRow = z.infer<typeof cashUpRowSchema>;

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

export const addQuickSaleInputSchema = z.object({
  shopId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  method: z.enum(['mpesa', 'cash']),
  received: z.string().max(20),
  note: z.string().max(400),
});

export const voidQuickSaleInputSchema = z.object({
  quickSaleId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  date: dayText,
  reason: z.string().max(400),
});

export const confirmCashUpInputSchema = z.object({
  shopId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  day: dayText,
  counted: z.string().max(20),
  takenOut: z.string().max(20),
  openingFloat: z.string().max(20),
  note: z.string().max(400),
});

export const voidCashUpInputSchema = z.object({
  cashUpId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  reason: z.string().max(400),
});
