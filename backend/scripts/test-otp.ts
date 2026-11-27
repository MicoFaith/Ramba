// Sends one real sign-in code so you can check your email or SMS setup:
//   npm run otp:test -- you@gmail.com
//   npm run otp:test -- 0788123456
import { assertConfigured, config } from '../src/config.js';
import { createOtpSender } from '../src/otp-senders.js';
import { parseIdentifier } from '../src/security.js';

const target = process.argv[2];
const to = target ? parseIdentifier(target) : null;
if (!to) {
  console.error('Give an email or a Rwandan phone number, for example: npm run otp:test -- you@gmail.com');
  process.exit(1);
}

assertConfigured();
console.log(`OTP_MODE=${config.otpMode}. Sending a test code to ${to.value} ...`);

try {
  await createOtpSender().send({ to, code: '123456', purpose: 'login' });
  console.log(
    config.otpMode === 'dev'
      ? 'DEV mode only prints codes (above). Set OTP_MODE=live in .env to really send.'
      : 'Sent. Check the inbox (and spam) or the phone. The test code is 123456.',
  );
} catch (error) {
  console.error('Could not send:', error instanceof Error ? error.message : error);
  process.exit(1);
}
