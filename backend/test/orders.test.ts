import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import { api, signUp, startTestApp } from './helpers.js';

const customer = { name: 'Faith Mico', phone: '0788123456', address: 'Kimironko, KG 11 Ave' };
const wait = (ms = 250) => new Promise((resolve) => setTimeout(resolve, ms));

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
    assert.equal(response.body.shipments[0].status, 'awaiting_payment');
  });

  it('marks the order paid once the customer approves, and Ramba items go straight to delivery', async () => {
    const created = await post({ items: [{ productId: 'rubavu-chair', quantity: 1 }], customer, paymentMethod: 'momo' });
    assert.equal((await read(created.body.id)).body.status, 'pending_payment');
    await wait();
    const order = (await read(created.body.id)).body;
    assert.equal(order.status, 'paid');
    // Mock mode auto-dispatches Ramba stock so the buyer can confirm receipt.
    assert.equal(order.shipments[0].status, 'on_the_way');
  });

  it('reports a declined payment, cancels the delivery and puts the item back on sale', async () => {
    const before = (await api(base, 'GET', '/api/listings/muhazi-bench')).body.listing.quantity;
    const created = await post({
      items: [{ productId: 'muhazi-bench', quantity: 1 }],
      customer: { ...customer, phone: '0788123450' },
      paymentMethod: 'momo',
    });
    assert.equal((await api(base, 'GET', '/api/listings/muhazi-bench')).body.listing.quantity, before - 1);
    await wait();
    const order = (await read(created.body.id)).body;
    assert.equal(order.status, 'payment_failed');
    assert.ok(order.reason);
    assert.equal(order.shipments[0].status, 'cancelled');
    assert.equal((await api(base, 'GET', '/api/listings/muhazi-bench')).body.listing.quantity, before);
  });

  it('rejects non-MTN numbers, unknown products, cash and bad details', async () => {
    const airtel = await post({
      items: [{ productId: 'rubavu-chair', quantity: 1 }],
      customer: { ...customer, phone: '0732123456' },
      paymentMethod: 'momo',
    });
    assert.equal(airtel.status, 400);
    assert.equal((await post({ items: [{ productId: 'nope', quantity: 1 }], customer, paymentMethod: 'momo' })).status, 400);
    assert.equal((await post({ items: [], customer, paymentMethod: 'momo' })).status, 400);
    assert.equal((await post({ items: [{ productId: 'rubavu-chair', quantity: 1 }], customer, paymentMethod: 'cash' })).status, 400);
  });

  it('needs a login to order or to see orders', async () => {
    const item = { items: [{ productId: 'rubavu-chair', quantity: 1 }], customer, paymentMethod: 'momo' };
    assert.equal((await api(base, 'POST', '/api/orders', item)).status, 401);
    assert.equal((await api(base, 'GET', '/api/orders')).status, 401);
    assert.equal((await api(base, 'GET', '/api/orders', undefined, 'made-up-token')).status, 401);
  });

  it("lists only the customer's own orders, newest first, and hides other people's", async () => {
    const other = await signUp(base, 'other@gmail.com', 'Other Person');
    const mine = await post({ items: [{ productId: 'rubavu-chair', quantity: 1 }], customer, paymentMethod: 'momo' });
    const theirs = await post(
      { items: [{ productId: 'muhazi-bench', quantity: 2 }], customer, paymentMethod: 'momo' },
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
