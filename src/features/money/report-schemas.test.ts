import { describe, expect, it } from 'vitest';
import { monthReportSchema } from './report-schemas';

const report = {
  month_start: '2026-12-01',
  month_end: '2026-12-31',
  month_so_far: true,
  includes_staff_pay: false,
  orders: { count: 2, cash_minor: 1000000, mpesa_minor: 2000000 },
  quick_sales: { count: 2, cash_minor: 600000, mpesa_minor: 300000, discount_minor: 200000 },
  debt_payments: { cash_minor: 1000000, mpesa_minor: 3000000 },
  money_in: { cash_minor: 2600000, mpesa_minor: 5300000, total_minor: 7900000 },
  credit: {
    sold_count: 2,
    sold_minor: 11000000,
    written_off_count: 1,
    written_off_minor: 6000000,
    owed_count: 2,
    owed_minor: 10500000,
    overdue_minor: 6500000,
  },
  expenses: {
    total_minor: 3500000,
    cash_minor: 3500000,
    mpesa_minor: 0,
    by_category: [{ category: 'transport', total_minor: 500000 }],
  },
  top_items: [{ product_name: 'Dress', quantity: 6 }],
  net_minor: 4400000,
  profit: null,
};

const profit = {
  sales_earned_minor: 64000000,
  cogs_minor: 45000000,
  expenses_minor: 500000,
  profit_minor: 18500000,
  missing_cost_units: 2,
  missing_cost_items: ['Bag'],
};

describe('monthReportSchema', () => {
  it('accepts a manager report with no profit', () => {
    expect(monthReportSchema.safeParse(report).success).toBe(true);
  });

  it('accepts an owner report with profit, including a loss', () => {
    expect(monthReportSchema.safeParse({ ...report, profit }).success).toBe(true);
    expect(
      monthReportSchema.safeParse({ ...report, profit: { ...profit, profit_minor: -100 } }).success,
    ).toBe(true);
  });

  it('refuses a report with no profit key at all', () => {
    const { profit: omitted, ...rest } = report;
    void omitted;
    expect(monthReportSchema.safeParse(rest).success).toBe(false);
  });

  it('accepts a loss and reversed debt payments', () => {
    const odd = {
      ...report,
      net_minor: -500,
      debt_payments: { cash_minor: -100, mpesa_minor: 0 },
      money_in: { cash_minor: -100, mpesa_minor: 0, total_minor: -100 },
    };
    expect(monthReportSchema.safeParse(odd).success).toBe(true);
  });

  it('refuses an unknown expense category and a negative expense', () => {
    const badCategory = {
      ...report,
      expenses: { ...report.expenses, by_category: [{ category: 'bribes', total_minor: 1 }] },
    };
    expect(monthReportSchema.safeParse(badCategory).success).toBe(false);
    expect(
      monthReportSchema.safeParse({ ...report, expenses: { ...report.expenses, total_minor: -1 } })
        .success,
    ).toBe(false);
  });

  it('refuses an answer with a missing part', () => {
    const { credit, ...rest } = report;
    void credit;
    expect(monthReportSchema.safeParse(rest).success).toBe(false);
  });
});
