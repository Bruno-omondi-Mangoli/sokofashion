import { z } from 'zod';
import { SHOP_LINK_PATTERN } from '@/features/storefront/view';

/* What the database function list_product_costs answers. Only the owner can ask. */
export const costListSchema = z.array(
  z.object({
    product_id: z.string().uuid(),
    name: z.string(),
    status: z.enum(['draft', 'active', 'archived']),
    price_minor: z.number().int().nonnegative(),
    cost_minor: z.number().int().nonnegative().nullable(),
    cost_from: z.string().nullable(),
  }),
);
export type CostList = z.infer<typeof costListSchema>;

/* What the browser may send. The shop and the owner check always come from the database. */
export const setProductCostInputSchema = z.object({
  shopId: z.string().uuid(),
  slug: z.string().regex(SHOP_LINK_PATTERN),
  productId: z.string().uuid(),
  cost: z.string().max(20),
  from: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
});
