/* Short keys carried in the address after an action, and the words shown for each */
export function expenseProblem(code: string | undefined): string {
  switch (code) {
    case '42501':
      return 'denied';
    case '22023':
      return 'invalid';
    case 'SF016':
      return 'limit';
    default:
      return 'failed';
  }
}

export function voidProblem(code: string | undefined): string {
  switch (code) {
    case '42501':
      return 'denied';
    case '22023':
      return 'reason';
    case 'SF017':
      return 'done';
    default:
      return 'failed';
  }
}

const messages = new Map<string, string>([
  ['denied', 'Only the owner or a manager can do that. Staff pay is for the owner only.'],
  [
    'invalid',
    'Please check the amount, the date (today or up to 7 days back) and the note. An Other expense needs a note.',
  ],
  ['limit', 'Too many expenses were added in the last 24 hours. Please try again later.'],
  ['failed', 'That did not work. Please try again.'],
  ['amountformat', 'Please type the amount, such as 1500.'],
  ['reason', 'Please give a reason of at least 3 characters.'],
  ['done', 'That expense was already cancelled.'],
]);

export function problemMessage(key: string | undefined): string | null {
  return key ? (messages.get(key) ?? null) : null;
}
