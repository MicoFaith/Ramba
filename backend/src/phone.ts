/**
 * Turns what a person typed into MTN's format (250 + 9 digits).
 * Accepts 078..., 78..., 25078... and +25078.... Returns null if it is not a
 * Rwandan mobile number.
 */
export function normalizeRwandaPhone(input: string): string | null {
  let digits = input.replace(/\D/g, '');
  if (digits.startsWith('250')) digits = digits.slice(3);
  else if (digits.startsWith('0')) digits = digits.slice(1);
  if (!/^7[2389]\d{7}$/.test(digits)) return null;
  return `250${digits}`;
}

/** MTN Rwanda numbers start 078 or 079. Airtel (072, 073) cannot pay with MTN MoMo. */
export function isMtnNumber(msisdn: string): boolean {
  return /^250(78|79)/.test(msisdn);
}
