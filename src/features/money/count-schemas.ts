import { z } from 'zod';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';

export const countableProductSchema = z.object({
  product_id: z.string().uuid(),
  name: z.string(),
});
export type CountableProduct = z.infer<typeof countableProductSchema>;

const countItemSchema = z.object({
  product_name: z.string(),
  counted_qty: z.number().int().nonnegative().nullable(),
  expected_qty: z.number().int().nonnegative(),
  unit_price_minor: z.number().int().nonnegative(),
});

export const closingCountReportSchema = z.array(
  z.object({
    id: z.string().uuid(),
    created_at: z.string(),
    counted_by_role: z.string(),
    counted_cash_minor: z.number().int().nonnegative(),
    expected_cash_minor: z.number().int(),
    cash_difference_minor: z.number().int(),
    float_known: z.boolean(),
    note: z.string().nullable(),
    cash_after_minor: z.number().int(),
    /* Empty on counts saved before M-Pesa was added */
    counted_mpesa_minor: z.number().int().nonnegative().nullable(),
    expected_mpesa_minor: z.number().int().nullable(),
    mpesa_difference_minor: z.number().int().nullable(),
    mpesa_after_minor: z.number().int().nullable(),
    items: z.array(countItemSchema),
  }),
);
export type ClosingCountReport = z.infer<typeof closingCountReportSchema>;

/* What the browser may send. The expected figures never come from the browser. */
export const closingCountInputSchema = z.object({
  shopId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  counted: z.string().max(20),
  mpesa: z.string().max(20),
  note: z.string().max(400),
});
