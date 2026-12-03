/* Short keys carried in the address after an action, and the words shown for each */
export function expenseProblem(code: string | undefined): string {
  switch (code) {
    case '42501':
      return 'denied';
    case '22023':
      return 'invalid';
    case 'SF016':
      return 'limit';
    case 'SF019':
      return 'closed';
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
    case 'SF019':
      return 'closed';
    default:
      return 'failed';
  }
}

export function quickSaleProblem(code: string | undefined): string {
  switch (code) {
    case '42501':
      return 'denied';
    case '22023':
      return 'saleinvalid';
    case 'SF001':
      return 'stock';
    case 'SF002':
      return 'unavailable';
    case 'SF018':
      return 'salelimit';
    case 'SF019':
      return 'closed';
    default:
      return 'failed';
  }
}

export function cashUpProblem(code: string | undefined): string {
  switch (code) {
    case '42501':
      return 'ownerdenied';
    case '22023':
      return 'cashinvalid';
    case 'SF020':
      return 'counted';
    default:
      return 'failed';
  }
}

export function voidCashUpProblem(code: string | undefined): string {
  switch (code) {
    case '42501':
      return 'ownerdenied';
    case '22023':
      return 'latest';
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
  ['done', 'That was already cancelled.'],
  [
    'closed',
    'The cash for that day is already counted. The owner can cancel the cash up to reopen it.',
  ],
  ['ownerdenied', 'Only the owner can do that.'],
  ['noitems', 'Please type a quantity for at least one item.'],
  [
    'saleinvalid',
    'Please check the items and the amount. You cannot receive more than the list price, and a lower amount needs a note of at least 3 characters.',
  ],
  ['stock', 'There is not enough stock for one of the items.'],
  ['unavailable', 'One of the items is not available.'],
  ['salelimit', 'Too many quick sales were recorded in the last 24 hours.'],
  [
    'cashinvalid',
    'Please check the day and the amounts. Cash taken out cannot be more than the cash counted, and a difference needs a note.',
  ],
  ['counted', 'That day is already counted.'],
  ['latest', 'Only the latest cash up can be cancelled.'],
]);

export function problemMessage(key: string | undefined): string | null {
  return key ? (messages.get(key) ?? null) : null;
}
