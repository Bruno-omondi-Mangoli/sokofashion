import { describe, expect, it } from 'vitest';
import { MAX_SALE_LINES, parseSaleLines } from './lines';

const id = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;

function form(entries: Record<string, string>): FormData {
  const data = new FormData();
  for (const [key, value] of Object.entries(entries)) {
    data.append(key, value);
  }
  return data;
}

describe('parseSaleLines', () => {
  it('reads the items that have a quantity', () => {
    const result = parseSaleLines(form({ [`qty_${id(1)}`]: '2', [`qty_${id(2)}`]: '1' }));
    expect(result).toEqual({
      ok: true,
      lines: [
        { variant_id: id(1), quantity: 2 },
        { variant_id: id(2), quantity: 1 },
      ],
    });
  });

  it('ignores empty and zero quantities and other fields', () => {
    const result = parseSaleLines(
      form({
        shopId: 'x',
        method: 'cash',
        [`qty_${id(1)}`]: '',
        [`qty_${id(2)}`]: '0',
        [`qty_${id(3)}`]: ' 3 ',
      }),
    );
    expect(result).toEqual({ ok: true, lines: [{ variant_id: id(3), quantity: 3 }] });
  });

  it('asks for at least one item', () => {
    expect(parseSaleLines(form({}))).toEqual({ ok: false, problem: 'noitems' });
    expect(parseSaleLines(form({ [`qty_${id(1)}`]: '0' }))).toEqual({
      ok: false,
      problem: 'noitems',
    });
  });

  it('accepts 50 and refuses more', () => {
    expect(parseSaleLines(form({ [`qty_${id(1)}`]: '50' })).ok).toBe(true);
    for (const bad of ['51', '100', '-1', '1.5', 'abc', '1e1', '+2']) {
      expect(parseSaleLines(form({ [`qty_${id(1)}`]: bad }))).toEqual({
        ok: false,
        problem: 'saleinvalid',
      });
    }
  });

  it('refuses a variant id that is not a lowercase uuid', () => {
    const upper = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'.toUpperCase();
    for (const bad of ['qty_not-a-uuid', `qty_${upper}`, 'qty_', `qty_${id(1)}x`]) {
      expect(parseSaleLines(form({ [bad]: '1' }))).toEqual({
        ok: false,
        problem: 'saleinvalid',
      });
    }
  });

  it('accepts the line limit and refuses one more', () => {
    const many = (count: number) =>
      form(Object.fromEntries(Array.from({ length: count }, (_, i) => [`qty_${id(i + 1)}`, '1'])));
    expect(parseSaleLines(many(MAX_SALE_LINES)).ok).toBe(true);
    expect(parseSaleLines(many(MAX_SALE_LINES + 1))).toEqual({
      ok: false,
      problem: 'saleinvalid',
    });
  });
});
