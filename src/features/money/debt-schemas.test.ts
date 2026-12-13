import { describe, expect, it } from 'vitest';
import { addCreditSaleInputSchema, debtBookSchema } from './debt-schemas';

const debt = {
  id: '00000000-0000-4000-8000-000000000001',
  customer_name: 'Mama Wanjiku',
  customer_phone: null,
  sale_date: '2026-12-13',
  due_date: '2026-12-27',
  list_total_minor: 15000000,
  paid_minor: 5000000,
  balance_minor: 10000000,
  overdue: false,
  items: [{ product_name: 'Dress', variant_label: 'M / Red', quantity: 1 }],
  payments: [],
};

describe('debtBookSchema', () => {
  it('accepts an attendant answer with no phone and no payments', () => {
    expect(debtBookSchema.safeParse({ credit_limit_minor: 40000000, debts: [debt] }).success).toBe(
      true,
    );
  });

  it('accepts an empty book', () => {
    expect(debtBookSchema.safeParse({ credit_limit_minor: 0, debts: [] }).success).toBe(true);
  });

  it('refuses a debt with no balance left', () => {
    expect(
      debtBookSchema.safeParse({
        credit_limit_minor: 0,
        debts: [{ ...debt, balance_minor: 0 }],
      }).success,
    ).toBe(false);
  });
});

describe('addCreditSaleInputSchema', () => {
  const input = {
    shopId: '00000000-0000-4000-8000-000000000002',
    slug: 'mama-njeri',
    name: 'Mama Wanjiku',
    phone: '0712345678',
    dueDays: '14',
    paidNow: '500',
    method: 'cash',
    note: '',
  };

  it('accepts a normal credit sale', () => {
    expect(addCreditSaleInputSchema.safeParse(input).success).toBe(true);
  });

  it('refuses a due period that is not on the list', () => {
    expect(addCreditSaleInputSchema.safeParse({ ...input, dueDays: '5' }).success).toBe(false);
  });

  it('refuses an unknown payment method', () => {
    expect(addCreditSaleInputSchema.safeParse({ ...input, method: 'card' }).success).toBe(false);
  });
});
