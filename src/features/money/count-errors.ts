export function closingCountProblem(code: string | undefined): string {
  switch (code) {
    case '42501':
      return 'denied';
    case '22023':
      return 'countinvalid';
    case 'SF002':
      return 'unavailable';
    case 'SF021':
      return 'countlimit';
    default:
      return 'failed';
  }
}

const messages = new Map<string, string>([
  ['denied', 'You are not on this shop team.'],
  ['countinvalid', 'Please check the amounts. Use whole numbers for the stock.'],
  ['unavailable', 'One of the items is not available.'],
  ['countlimit', 'Too many counts were saved today.'],
  ['amountformat', 'Please type the cash amount, such as 15000.'],
  ['mpesaformat', 'Please type the M-Pesa total, such as 8000. Type 0 if nothing came in.'],
  ['failed', 'That did not work. Please try again.'],
]);

export function countProblemMessage(key: string | undefined): string | null {
  return key ? (messages.get(key) ?? null) : null;
}
