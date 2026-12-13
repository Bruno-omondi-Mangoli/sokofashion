import { z } from 'zod';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';

const minor = z.number().int().nonnegative();
const methodSchema = z.enum(['mpesa', 'cash']);

const debtPaymentSchema = z.object({
  id: z.string().uuid(),
  method: methodSchema,
  amount_minor: z.number().int().positive(),
  pay_date: z.string(),
  reversed: z.boolean(),
});

const debtSchema = z.object({
  id: z.string().uuid(),
  customer_name: z.string(),
  /* Empty for attendants */
  customer_phone: z.string().nullable(),
  sale_date: z.string(),
  due_date: z.string(),
  list_total_minor: z.number().int().positive(),
  paid_minor: minor,
  balance_minor: z.number().int().positive(),
  overdue: z.boolean(),
  items: z.array(
    z.object({
      product_name: z.string(),
      variant_label: z.string(),
      quantity: z.number().int().positive(),
    }),
  ),
  /* Only the owner gets the payment list */
  payments: z.array(debtPaymentSchema),
});

export const debtBookSchema = z.object({
  credit_limit_minor: minor,
  debts: z.array(debtSchema),
});
export type DebtBook = z.infer<typeof debtBookSchema>;
export type Debt = z.infer<typeof debtSchema>;

/* What the browser may send. Totals, balances and limits are always worked out by the database. */
export const DUE_DAY_CHOICES = ['7', '14', '30', '60', '90'] as const;

export const addCreditSaleInputSchema = z.object({
  shopId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  name: z.string().max(100),
  phone: z.string().max(30),
  dueDays: z.enum(DUE_DAY_CHOICES),
  paidNow: z.string().max(20),
  method: methodSchema,
  note: z.string().max(400),
});

export const addDebtPaymentInputSchema = z.object({
  creditSaleId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  method: methodSchema,
  amount: z.string().max(20),
});

export const voidDebtPaymentInputSchema = z.object({
  paymentId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  reason: z.string().max(400),
});

export const debtReasonInputSchema = z.object({
  creditSaleId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  reason: z.string().max(400),
});

export const creditLimitInputSchema = z.object({
  shopId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  limit: z.string().max(20),
});
