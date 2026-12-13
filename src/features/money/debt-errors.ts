/* Adding a credit sale or a payment */
export function debtProblem(code: string | undefined): string {
  switch (code) {
    case '42501':
      return 'denied';
    case '22023':
      return 'debtinvalid';
    case 'SF001':
      return 'stock';
    case 'SF002':
      return 'unavailable';
    case 'SF019':
      return 'closed';
    case 'SF022':
      return 'debtlimit';
    case 'SF023':
      return 'creditlimit';
    case 'SF024':
      return 'overpay';
    case 'SF025':
      return 'notopen';
    default:
      return 'failed';
  }
}

/* Reversing a payment, cancelling a credit sale and writing off a debt */
export function debtAdminProblem(code: string | undefined): string {
  switch (code) {
    case '42501':
      return 'denied';
    case '22023':
      return 'reason';
    case 'SF017':
      return 'done';
    case 'SF019':
      return 'closed';
    case 'SF025':
      return 'notopen';
    case 'SF026':
      return 'haspayments';
    default:
      return 'failed';
  }
}

export function creditLimitProblem(code: string | undefined): string {
  switch (code) {
    case '42501':
      return 'denied';
    case '22023':
      return 'limitinvalid';
    default:
      return 'failed';
  }
}

const messages = new Map<string, string>([
  ['denied', 'You are not allowed to do that. Only the owner can reverse, cancel or write off.'],
  [
    'debtinvalid',
    'Please check the customer name, the phone number (such as 0712345678), the due date and the amounts. A sale that is paid in full is a quick sale.',
  ],
  ['stock', 'There is not enough stock for one of the items.'],
  ['unavailable', 'One of the items is not available.'],
  [
    'closed',
    'The cash for that day is already counted. The owner can cancel the cash up to reopen it. M-Pesa is not affected.',
  ],
  ['debtlimit', 'Too many credit sales or payments were recorded in the last 24 hours.'],
  [
    'creditlimit',
    'This would take the customer above the credit limit the owner set. The owner can raise the limit on the Debts page.',
  ],
  ['overpay', 'That is more than the customer still owes.'],
  ['notopen', 'That debt is already paid, cancelled or written off.'],
  ['haspayments', 'This sale has payments. Reverse the payments first.'],
  ['reason', 'Please give a reason of at least 3 characters.'],
  ['done', 'That was already done.'],
  ['limitinvalid', 'Please type a limit such as 5000. Type 0 to switch credit sales off.'],
  ['amountformat', 'Please type the amount, such as 1500.'],
  ['noitems', 'Please type a quantity for at least one item.'],
  ['saleinvalid', 'Please check the items. Use whole numbers.'],
  ['failed', 'That did not work. Please try again.'],
]);

export function debtProblemMessage(key: string | undefined): string | null {
  return key ? (messages.get(key) ?? null) : null;
}
