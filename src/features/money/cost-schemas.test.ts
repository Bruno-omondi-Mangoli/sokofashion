import { describe, expect, it } from 'vitest';
import { costListSchema, setProductCostInputSchema } from './cost-schemas';

const row = {
  product_id: '00000000-0000-4000-8000-000000000001',
  name: 'Dress',
  status: 'active',
  price_minor: 15000000,
  cost_minor: 12000000,
  cost_from: '2026-12-14',
};

describe('costListSchema', () => {
  it('accepts a product with a cost and one without', () => {
    expect(
      costListSchema.safeParse([row, { ...row, cost_minor: null, cost_from: null }]).success,
    ).toBe(true);
  });

  it('refuses a negative cost and an unknown status', () => {
    expect(costListSchema.safeParse([{ ...row, cost_minor: -1 }]).success).toBe(false);
    expect(costListSchema.safeParse([{ ...row, status: 'gone' }]).success).toBe(false);
  });
});

describe('setProductCostInputSchema', () => {
  const input = {
    shopId: '00000000-0000-4000-8000-000000000002',
    slug: 'mama-njeri',
    productId: '00000000-0000-4000-8000-000000000001',
    cost: '1200',
    from: '2026-12-14',
  };

  it('accepts a normal request', () => {
    expect(setProductCostInputSchema.safeParse(input).success).toBe(true);
  });

  it('refuses a badly formed date and a very long cost', () => {
    expect(setProductCostInputSchema.safeParse({ ...input, from: '14/12/2026' }).success).toBe(
      false,
    );
    expect(setProductCostInputSchema.safeParse({ ...input, cost: '1'.repeat(21) }).success).toBe(
      false,
    );
  });
});
