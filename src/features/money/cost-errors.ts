export function costProblem(code: string | undefined): string {
  switch (code) {
    case '42501':
      return 'denied';
    case '22023':
      return 'costinvalid';
    case 'SF002':
      return 'unavailable';
    default:
      return 'failed';
  }
}

const messages = new Map<string, string>([
  ['denied', 'Only the owner can change costs.'],
  ['costinvalid', 'Please check the cost and the date. The date is today or up to 400 days back.'],
  ['unavailable', 'That item is not available.'],
  ['amountformat', 'Please type the cost, such as 800. Type 0 if it cost nothing.'],
  ['failed', 'That did not work. Please try again.'],
]);

export function costProblemMessage(key: string | undefined): string | null {
  return key ? (messages.get(key) ?? null) : null;
}
