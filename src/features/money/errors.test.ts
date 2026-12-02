import { describe, expect, it } from 'vitest';
import { expenseProblem, problemMessage, voidProblem } from './errors';

describe('expenseProblem and voidProblem', () => {
  it('maps the database codes to keys', () => {
    expect(expenseProblem('42501')).toBe('denied');
    expect(expenseProblem('22023')).toBe('invalid');
    expect(expenseProblem('SF016')).toBe('limit');
    expect(expenseProblem('XX000')).toBe('failed');
    expect(voidProblem('SF017')).toBe('done');
    expect(voidProblem('22023')).toBe('reason');
    expect(voidProblem(undefined)).toBe('failed');
  });
});

describe('problemMessage', () => {
  it('has a sentence for every key the actions can produce', () => {
    for (const key of ['denied', 'invalid', 'limit', 'failed', 'amountformat', 'reason', 'done']) {
      expect(problemMessage(key)?.length).toBeGreaterThan(10);
    }
  });
  it('ignores anything else, including names that exist on every object', () => {
    for (const bad of [undefined, '', 'toString', '__proto__', '<script>']) {
      expect(problemMessage(bad)).toBeNull();
    }
  });
});
