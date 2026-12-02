export const EXPENSE_CATEGORIES = [
  'stock_purchase',
  'transport',
  'rent',
  'airtime',
  'staff_pay',
  'other',
] as const;
export type ExpenseCategory = (typeof EXPENSE_CATEGORIES)[number];

export const categoryLabels: Record<ExpenseCategory, string> = {
  stock_purchase: 'Stock purchase',
  transport: 'Transport',
  rent: 'Rent',
  airtime: 'Airtime',
  staff_pay: 'Staff pay',
  other: 'Other',
};

export const EXPENSE_SOURCES = ['cash', 'mpesa'] as const;
export type ExpenseSource = (typeof EXPENSE_SOURCES)[number];

export const sourceLabels: Record<ExpenseSource, string> = {
  cash: 'Cash',
  mpesa: 'M-Pesa',
};

/* Staff pay is for the owner only. The database enforces it, this only hides the choice. */
export function categoriesFor(isOwner: boolean): ExpenseCategory[] {
  return EXPENSE_CATEGORIES.filter((category) => isOwner || category !== 'staff_pay');
}
