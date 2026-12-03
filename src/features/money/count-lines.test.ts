import { describe, expect, it } from 'vitest';
import { MAX_COUNT_LINES, parseCountLines } from './lines';

const id = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;

function form(entries: Record<string, string>): FormData {
  const data = new FormData();
  for (const [key, value] of Object.entries(entries)) {
    data.append(key, value);
  }
  return data;
}

describe('parseCountLines', () => {
  it('reads typed counts and keeps zero', () => {
    expect(parseCountLines(form({ [`count_${id(1)}`]: '8', [`count_${id(2)}`]: '0' }))).toEqual({
      ok: true,
      lines: [
        { product_id: id(1), quantity: 8 },
        { product_id: id(2), quantity: 0 },
      ],
    });
  });

  it('treats empty fields and other fields as not counted', () => {
    expect(parseCountLines(form({ counted: '500', [`count_${id(1)}`]: '  ' }))).toEqual({
      ok: true,
      lines: [],
    });
  });

  it('accepts 100000 and refuses more or odd values', () => {
    expect(parseCountLines(form({ [`count_${id(1)}`]: '100000' })).ok).toBe(true);
    for (const bad of ['100001', '-1', '1.5', 'abc', '1e3', '+2', '1234567']) {
      expect(parseCountLines(form({ [`count_${id(1)}`]: bad }))).toEqual({
        ok: false,
        problem: 'countinvalid',
      });
    }
  });

  it('refuses an id that is not a lowercase uuid', () => {
    const upper = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'.toUpperCase();
    for (const bad of ['count_nope', `count_${upper}`, 'count_']) {
      expect(parseCountLines(form({ [bad]: '1' }))).toEqual({
        ok: false,
        problem: 'countinvalid',
      });
    }
  });

  it('accepts the line limit and refuses one more', () => {
    const many = (count: number) =>
      form(
        Object.fromEntries(Array.from({ length: count }, (_, i) => [`count_${id(i + 1)}`, '1'])),
      );
    expect(parseCountLines(many(MAX_COUNT_LINES)).ok).toBe(true);
    expect(parseCountLines(many(MAX_COUNT_LINES + 1))).toEqual({
      ok: false,
      problem: 'countinvalid',
    });
  });
});
