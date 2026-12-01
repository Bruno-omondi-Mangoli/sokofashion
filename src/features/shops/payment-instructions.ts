export const INSTRUCTIONS_MAX = 300;

/* Browsers send line breaks as two characters. This makes them one, and trims the ends. */
export function cleanInstructions(text: string): string {
  return text.replace(/\r\n?/g, '\n').trim();
}

export function instructionsTooLong(text: string): boolean {
  return cleanInstructions(text).length > INSTRUCTIONS_MAX;
}
