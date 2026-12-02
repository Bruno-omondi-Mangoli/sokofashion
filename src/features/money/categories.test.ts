import { describe, expect, it } from 'vitest';
import {
  EXPENSE_CATEGORIES,
  EXPENSE_SOURCES,
  categoriesFor,
  categoryLabels,
  sourceLabels,
} from './categories';

describe('labels', () => {
  it('has a label for every category and source', () => {
    for (const category of EXPENSE_CATEGORIES) {
      expect(categoryLabels[category].length).toBeGreaterThan(0);
    }
    for (const source of EXPENSE_SOURCES) {
      expect(sourceLabels[source].length).toBeGreaterThan(0);
    }
  });
});

describe('categoriesFor', () => {
  it('gives the owner every category', () => {
    expect(categoriesFor(true)).toHaveLength(6);
  });
  it('hides staff pay from everybody else', () => {
    const list = categoriesFor(false);
    expect(list).toHaveLength(5);
    expect(list).not.toContain('staff_pay');
  });
});
