import { describe, expect, it } from 'vitest';
import { INSTRUCTIONS_MAX, cleanInstructions, instructionsTooLong } from './payment-instructions';

describe('cleanInstructions', () => {
  it('makes line breaks one character and trims the ends', () => {
    expect(cleanInstructions('  Till 123456\r\nName: Wanjiku  ')).toBe(
      'Till 123456\nName: Wanjiku',
    );
  });
  it('turns only spaces into an empty text', () => {
    expect(cleanInstructions('   ')).toBe('');
  });
});

describe('instructionsTooLong', () => {
  it('allows exactly the limit and refuses one more', () => {
    expect(instructionsTooLong('x'.repeat(INSTRUCTIONS_MAX))).toBe(false);
    expect(instructionsTooLong('x'.repeat(INSTRUCTIONS_MAX + 1))).toBe(true);
  });
});
