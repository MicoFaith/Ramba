import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import { api, signUp, startTestApp } from './helpers.js';

const customer = { name: 'Faith Mico', phone: '0788123456', address: 'Kimironko, KG 11 Ave' };

describe('orders and MoMo payments (mock provider)', () => {
  let base = '';
  let close: () => void = () => {};
  let token = '';

  before(async () => {
    ({ base, close } = await startTestApp());
    token = await signUp(base, 'buyer@gmail.com');
  });
  after(() => close());

  const post = (body: unknown, as = token) => api(base, 'POST', '/api/orders', body, as);
  const read = (id: string, as = token) => api(base, 'GET', `/api/orders/${id}`, undefined, as);

  it('prices the order on the server and starts a MoMo payment', async () => {
    const response = await post({
      items: [
        { productId: 'lamu-armchair', quantity: 1 },
        { productId: 'kivu-sideboard', quantity: 2 },
      ],
      customer,
      paymentMethod: 'momo',
      totalFrw: 1, // ignored on purpose
    });
    assert.equal(response.status, 201);
    assert.equal(response.body.totalFrw, 120000 + 2 * 250000);
    assert.equal(response.body.status, 'pending_payment');
    assert.equal(response.body.lines.length, 2);
  });

  it('marks the order paid once the customer approves', async () => {
    const created = await post({ items: [{ productId: 'rubavu-chair', quantity: 1 }], customer, paymentMethod: 'momo' });
    assert.equal((await read(created.body.id)).body.status, 'pending_payment');
    await new Promise((resolve) => setTimeout(resolve, 200));
    assert.equal((await read(created.body.id)).body.status, 'paid');
  });

  it('reports a declined payment so the app can offer a retry', async () => {
    const created = await post({
      items: [{ productId: 'rubavu-chair', quantity: 1 }],
      customer: { ...customer, phone: '0788123450' },
      paymentMethod: 'momo',
    });
    await new Promise((resolve) => setTimeout(resolve, 200));
    const order = (await read(created.body.id)).body;
    assert.equal(order.status, 'payment_failed');
    assert.ok(order.reason);
  });

  it('confirms pay on handover straight away', async () => {
    const response = await post({ items: [{ productId: 'muhazi-bench', quantity: 1 }], customer, paymentMethod: 'cash' });
    assert.equal(response.body.status, 'confirmed');
  });

  it('rejects non-MTN numbers, unknown products and bad details', async () => {
    const airtel = await post({
      items: [{ productId: 'rubavu-chair', quantity: 1 }],
      customer: { ...customer, phone: '0732123456' },
      paymentMethod: 'momo',
    });
    assert.equal(airtel.status, 400);
    assert.equal((await post({ items: [{ productId: 'nope', quantity: 1 }], customer, paymentMethod: 'cash' })).status, 400);
    assert.equal((await post({ items: [], customer, paymentMethod: 'cash' })).status, 400);
  });

  it('needs a login to order or to see orders', async () => {
    const item = { items: [{ productId: 'rubavu-chair', quantity: 1 }], customer, paymentMethod: 'cash' };
    assert.equal((await api(base, 'POST', '/api/orders', item)).status, 401);
    assert.equal((await api(base, 'GET', '/api/orders')).status, 401);
    assert.equal((await api(base, 'GET', '/api/orders', undefined, 'made-up-token')).status, 401);
  });

  it("lists only the customer's own orders, newest first, and hides other people's", async () => {
    const other = await signUp(base, 'other@gmail.com', 'Other Person');
    const mine = await post({ items: [{ productId: 'rubavu-chair', quantity: 1 }], customer, paymentMethod: 'cash' });
    const theirs = await post(
      { items: [{ productId: 'muhazi-bench', quantity: 2 }], customer, paymentMethod: 'cash' },
      other,
    );

    const myList = (await api(base, 'GET', '/api/orders', undefined, token)).body.orders as { id: string; createdAt: string }[];
    assert.ok(myList.some((order) => order.id === mine.body.id));
    assert.ok(!myList.some((order) => order.id === theirs.body.id));
    const dates = myList.map((order) => order.createdAt);
    assert.deepEqual(dates, [...dates].sort().reverse());

    const otherList = (await api(base, 'GET', '/api/orders', undefined, other)).body.orders as { id: string }[];
    assert.deepEqual(otherList.map((order) => order.id), [theirs.body.id]);

    assert.equal((await read(theirs.body.id, token)).status, 404);
    assert.equal((await read(theirs.body.id, other)).status, 200);
  });
});
