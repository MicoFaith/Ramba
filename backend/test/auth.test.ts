import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import { RoutingOtpSender } from '../src/otp-senders.js';
import { api, signUp, startTestApp } from './helpers.js';

describe('accounts', () => {
  let base = '';
  let close: () => void = () => {};

  before(async () => {
    ({ base, close } = await startTestApp());
  });
  after(() => close());

  it('signs up with an email, confirms the code and stays logged in', async () => {
    const started = await api(base, 'POST', '/api/auth/signup', {
      name: 'Faith Mico',
      identifier: 'Faith@Gmail.com',
      password: 'secret12',
    });
    assert.equal(started.status, 200);
    assert.match(started.body.devCode, /^\d{6}$/);

    const wrong = await api(base, 'POST', '/api/auth/verify', {
      identifier: 'faith@gmail.com',
      purpose: 'signup',
      code: started.body.devCode === '000000' ? '111111' : '000000',
    });
    assert.equal(wrong.status, 400);
    assert.equal(wrong.body.code, 'wrong_code');

    const verified = await api(base, 'POST', '/api/auth/verify', {
      identifier: 'faith@gmail.com',
      purpose: 'signup',
      code: started.body.devCode,
    });
    assert.equal(verified.status, 200);
    assert.equal(verified.body.user.name, 'Faith Mico');
    assert.equal(verified.body.user.email, 'faith@gmail.com');
    assert.equal(verified.body.user.passwordHash, undefined);

    const me = await api(base, 'GET', '/api/me', undefined, verified.body.token);
    assert.equal(me.status, 200);
    assert.equal(me.body.user.email, 'faith@gmail.com');
  });

  it('refuses a second account with the same email', async () => {
    const again = await api(base, 'POST', '/api/auth/signup', {
      name: 'Someone Else',
      identifier: 'faith@gmail.com',
      password: 'another12',
    });
    assert.equal(again.status, 409);
  });

  it('needs the right password, then a code, to log in', async () => {
    const bad = await api(base, 'POST', '/api/auth/login', { identifier: 'faith@gmail.com', password: 'nope' });
    assert.equal(bad.status, 401);
    const unknown = await api(base, 'POST', '/api/auth/login', { identifier: 'ghost@gmail.com', password: 'secret12' });
    assert.equal(unknown.status, 401);
    assert.equal(unknown.body.error, bad.body.error); // does not reveal which accounts exist

    const ok = await api(base, 'POST', '/api/auth/login', { identifier: 'faith@gmail.com', password: 'secret12' });
    assert.equal(ok.status, 200);
    const verified = await api(base, 'POST', '/api/auth/verify', {
      identifier: 'faith@gmail.com',
      purpose: 'login',
      code: ok.body.devCode,
    });
    assert.equal(verified.status, 200);
    assert.ok(verified.body.token);

    // A code works only once.
    const reused = await api(base, 'POST', '/api/auth/verify', {
      identifier: 'faith@gmail.com',
      purpose: 'login',
      code: ok.body.devCode,
    });
    assert.equal(reused.status, 400);
  });

  it('works with a Rwandan phone number written in any common way', async () => {
    await signUp(base, '+250788111222', 'Aline Uwase');
    const login = await api(base, 'POST', '/api/auth/login', { identifier: '0788111222', password: 'secret12' });
    assert.equal(login.status, 200);
  });

  it('locks login for a while after too many wrong passwords', async () => {
    await signUp(base, 'lock@gmail.com');
    for (let i = 0; i < 5; i++) {
      await api(base, 'POST', '/api/auth/login', { identifier: 'lock@gmail.com', password: 'wrong' });
    }
    const locked = await api(base, 'POST', '/api/auth/login', { identifier: 'lock@gmail.com', password: 'secret12' });
    assert.equal(locked.status, 429);
  });

  it('resets a password with a code and logs the old sessions out', async () => {
    const token = await signUp(base, 'reset@gmail.com');
    const forgot = await api(base, 'POST', '/api/auth/forgot', { identifier: 'reset@gmail.com' });
    const verified = await api(base, 'POST', '/api/auth/verify', {
      identifier: 'reset@gmail.com',
      purpose: 'reset',
      code: forgot.body.devCode,
    });
    assert.equal(verified.status, 200);

    const reset = await api(base, 'POST', '/api/auth/reset', {
      resetToken: verified.body.resetToken,
      password: 'brandnew99',
    });
    assert.equal(reset.status, 200);

    assert.equal((await api(base, 'GET', '/api/me', undefined, token)).status, 401);
    assert.equal(
      (await api(base, 'POST', '/api/auth/login', { identifier: 'reset@gmail.com', password: 'secret12' })).status,
      401,
    );
    assert.equal(
      (await api(base, 'POST', '/api/auth/login', { identifier: 'reset@gmail.com', password: 'brandnew99' })).status,
      200,
    );
    // The reset token is single use.
    const again = await api(base, 'POST', '/api/auth/reset', {
      resetToken: verified.body.resetToken,
      password: 'brandnew99',
    });
    assert.equal(again.status, 400);
  });

  it('does not say whether an account exists when asked to reset', async () => {
    const forgot = await api(base, 'POST', '/api/auth/forgot', { identifier: 'nobody@gmail.com' });
    assert.equal(forgot.status, 200);
    assert.equal(forgot.body.devCode, undefined);
  });

  it('logs out', async () => {
    const token = await signUp(base, 'bye@gmail.com');
    assert.equal((await api(base, 'POST', '/api/auth/logout', {}, token)).status, 200);
    assert.equal((await api(base, 'GET', '/api/me', undefined, token)).status, 401);
  });

  it('rejects weak or malformed signups', async () => {
    const short = await api(base, 'POST', '/api/auth/signup', { name: 'A B', identifier: 'x@y.com', password: 'short' });
    assert.equal(short.status, 400);
    const badId = await api(base, 'POST', '/api/auth/signup', { name: 'A B', identifier: 'not-an-id', password: 'secret12' });
    assert.equal(badId.status, 400);
  });

  it('stops a code being guessed', async () => {
    const started = await api(base, 'POST', '/api/auth/signup', {
      name: 'Guess Me',
      identifier: 'guess@gmail.com',
      password: 'secret12',
    });
    const wrongCode = started.body.devCode === '000000' ? '111111' : '000000';
    for (let i = 0; i < 5; i++) {
      await api(base, 'POST', '/api/auth/verify', { identifier: 'guess@gmail.com', purpose: 'signup', code: wrongCode });
    }
    const late = await api(base, 'POST', '/api/auth/verify', {
      identifier: 'guess@gmail.com',
      purpose: 'signup',
      code: started.body.devCode,
    });
    assert.equal(late.status, 400); // the real code no longer works either
  });
});

describe('asking for a new code', () => {
  it('makes people wait between codes', async () => {
    const app = await startTestApp({ resendAfterMs: 60_000 });
    try {
      await api(app.base, 'POST', '/api/auth/signup', { name: 'Fast Fingers', identifier: 'fast@gmail.com', password: 'secret12' });
      const again = await api(app.base, 'POST', '/api/auth/resend', { identifier: 'fast@gmail.com', purpose: 'signup' });
      assert.equal(again.status, 429);
    } finally {
      app.close();
    }
  });
});

describe('delivering codes', () => {
  it('says plainly when there is no way to send to that kind of address', async () => {
    const app = await startTestApp({
      sender: new RoutingOtpSender(null, { send: async () => {} }), // SMS only
    });
    try {
      const email = await api(app.base, 'POST', '/api/auth/signup', {
        name: 'Mail Person',
        identifier: 'mail@gmail.com',
        password: 'secret12',
      });
      assert.equal(email.status, 400);
      assert.match(email.body.error, /phone number/);

      const phone = await api(app.base, 'POST', '/api/auth/signup', {
        name: 'Phone Person',
        identifier: '0788999000',
        password: 'secret12',
      });
      assert.equal(phone.status, 200);
    } finally {
      app.close();
    }
  });

  it('does not make people wait when the provider failed', async () => {
    let fail = true;
    const sent: string[] = [];
    const app = await startTestApp({
      resendAfterMs: 60_000,
      sender: {
        send: async ({ code }) => {
          if (fail) throw new Error('provider down');
          sent.push(code);
        },
      },
    });
    try {
      const body = { name: 'Retry Person', identifier: 'retry@gmail.com', password: 'secret12' };
      const first = await api(app.base, 'POST', '/api/auth/signup', body);
      assert.equal(first.status, 502);
      assert.equal(first.body.devCode, undefined);

      fail = false;
      const second = await api(app.base, 'POST', '/api/auth/signup', body);
      assert.equal(second.status, 200); // not blocked by a cooldown for a code that never arrived
      assert.equal(sent.length, 1);
    } finally {
      app.close();
    }
  });
});
