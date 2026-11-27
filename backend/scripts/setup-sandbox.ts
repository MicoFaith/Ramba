/**
 * One-time sandbox setup. MTN's sandbox needs an "API user" and an "API key"
 * that you create yourself with your subscription key.
 *
 *   1. Sign up at https://momodeveloper.mtn.com and subscribe to "Collections".
 *   2. Put the Primary key in backend/.env as MOMO_SUBSCRIPTION_KEY.
 *   3. Run:  npm run momo:setup
 *   4. Copy the two lines it prints into backend/.env, set MOMO_MODE=sandbox.
 */
import { randomUUID } from 'node:crypto';
import 'dotenv/config';

const base = process.env.MOMO_BASE_URL ?? 'https://sandbox.momodeveloper.mtn.com';
const subscriptionKey = process.env.MOMO_SUBSCRIPTION_KEY;

if (!subscriptionKey) {
  console.error('Add MOMO_SUBSCRIPTION_KEY to backend/.env first (see the steps at the top of this file).');
  process.exit(1);
}

const apiUser = randomUUID();

const created = await fetch(`${base}/v1_0/apiuser`, {
  method: 'POST',
  headers: {
    'X-Reference-Id': apiUser,
    'Ocp-Apim-Subscription-Key': subscriptionKey,
    'Content-Type': 'application/json',
  },
  body: JSON.stringify({ providerCallbackHost: 'localhost' }),
});
if (created.status !== 201) {
  console.error(`Could not create the API user (${created.status}): ${await created.text()}`);
  process.exit(1);
}

const keyResponse = await fetch(`${base}/v1_0/apiuser/${apiUser}/apikey`, {
  method: 'POST',
  headers: { 'Ocp-Apim-Subscription-Key': subscriptionKey },
});
if (!keyResponse.ok) {
  console.error(`Could not create the API key (${keyResponse.status}): ${await keyResponse.text()}`);
  process.exit(1);
}
const { apiKey } = (await keyResponse.json()) as { apiKey: string };

console.log('\nDone. Put these in backend/.env:\n');
console.log('MOMO_MODE=sandbox');
console.log(`MOMO_API_USER=${apiUser}`);
console.log(`MOMO_API_KEY=${apiKey}\n`);
