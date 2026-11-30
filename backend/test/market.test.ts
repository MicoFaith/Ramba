import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import { admin, api, signUp, startTestApp } from './helpers.js';

const customer = { name: 'Buyer Person', phone: '0788123456', address: 'Kimironko, KG 11 Ave' };
const wait = (ms = 250) => new Promise((resolve) => setTimeout(resolve, ms));

describe('marketplace: selling, renting, donating', () => {
  let base = '';
  let db: Awaited<ReturnType<typeof startTestApp>>['db'];
  let uploadsDir = '';
  let close: () => void = () => {};
  let seller = '';
  let buyer = '';
  let stranger = '';

  before(async () => {
    ({ base, db, uploadsDir, close } = await startTestApp());
    seller = await signUp(base, 'seller@gmail.com', 'Sandrine Uwase');
    buyer = await signUp(base, 'buyer2@gmail.com', 'Buyer Person');
    stranger = await signUp(base, 'stranger@gmail.com', 'Some Stranger');
  });
  after(() => close());

  const listing = (overrides: Record<string, unknown> = {}) => ({
    kind: 'sale',
    title: 'Oak dining table',
    description: 'Solid oak table, seats six. Small scratch on one side.',
    category: 'dining',
    condition: 'good',
    priceFrw: 100000,
    delivery: 'seller',
    district: 'Gasabo',
    pickupAddress: 'KG 9 Ave 12, Kimironko',
    quantity: 1,
    payoutPhone: '0788111222',
    ...overrides,
  });
  const sell = async (overrides: Record<string, unknown> = {}, as = seller) => {
    const response = await api(base, 'POST', '/api/listings', listing(overrides), as);
    assert.equal(response.status, 201, JSON.stringify(response.body));
    return response.body.listing as { id: string };
  };
  const order = async (items: unknown[], as = buyer) => {
    const created = await api(base, 'POST', '/api/orders', { items, customer, paymentMethod: 'momo' }, as);
    assert.equal(created.status, 201, JSON.stringify(created.body));
    await wait();
    const paid = await api(base, 'GET', `/api/orders/${created.body.id}`, undefined, as);
    assert.equal(paid.body.status, 'paid');
    return paid.body as { id: string; totalFrw: number; shipments: { id: string; status: string; actions: string[] }[] };
  };
  const step = (orderId: string, shipmentId: string, action: string, as: string) =>
    api(base, 'POST', `/api/orders/${orderId}/shipments/${shipmentId}/${action}`, {}, as);
  const transfers = async () => db.transfers.all();

  it('lets a seller post an item, shows it to everyone, and keeps the pickup address private', async () => {
    const item = await sell();
    const list = (await api(base, 'GET', '/api/listings')).body.listings as Record<string, unknown>[];
    const found = list.find((l) => l.id === item.id);
    assert.ok(found);
    assert.equal(found.sellerName, 'Sandrine');
    assert.equal(found.pickupAddress, undefined);
    assert.equal((await api(base, 'GET', '/api/listings/mine', undefined, seller)).body.listings.length >= 1, true);
    assert.equal((await api(base, 'GET', '/api/listings/mine', undefined, buyer)).body.listings.length, 0);
  });

  it('needs a login, a price, and a payout number to sell', async () => {
    assert.equal((await api(base, 'POST', '/api/listings', listing())).status, 401);
    const free = await api(base, 'POST', '/api/listings', listing({ priceFrw: 0, rentPerDayFrw: 0 }), seller);
    assert.equal(free.status, 400);
    const noPhone = await api(base, 'POST', '/api/listings', listing({ payoutPhone: undefined }), stranger);
    assert.equal(noPhone.status, 400);
    const airtel = await api(base, 'POST', '/api/listings', listing({ payoutPhone: '0732123456' }), stranger);
    assert.equal(airtel.status, 400);
  });

  it('a listing is for one thing only: extra prices are dropped, and it cannot be used another way', async () => {
    const forSale = await sell({ kind: 'sale', priceFrw: 100000, rentPerDayFrw: 5000, depositFrw: 20000 });
    const saved = (await api(base, 'GET', `/api/listings/${forSale.id}`)).body.listing;
    assert.equal(saved.kind, 'sale');
    assert.equal(saved.rentPerDayFrw, 0);
    assert.equal(saved.depositFrw, 0);
    const rentIt = await api(base, 'POST', '/api/orders', { items: [{ productId: forSale.id, quantity: 1, rentDays: 2 }], customer, paymentMethod: 'momo' }, buyer);
    assert.equal(rentIt.status, 400);

    const forRent = await sell({ kind: 'rent', priceFrw: 90000, rentPerDayFrw: 4000, depositFrw: 30000 });
    const rental = (await api(base, 'GET', `/api/listings/${forRent.id}`)).body.listing;
    assert.equal(rental.priceFrw, 0);
    assert.equal(rental.rentPerDayFrw, 4000);
    const buyIt = await api(base, 'POST', '/api/orders', { items: [{ productId: forRent.id, quantity: 1 }], customer, paymentMethod: 'momo' }, buyer);
    assert.equal(buyIt.status, 400);
    assert.match(buyIt.body.error, /not for sale/);
  });

  it('keeps prices realistic: too high is refused with the usual range, a rental needs a fair deposit', async () => {
    // A used dining item tops out at FRW 270,000.
    const high = await api(base, 'POST', '/api/listings', listing({ priceFrw: 900000 }), seller);
    assert.equal(high.status, 400);
    assert.match(high.body.error, /too high/);
    assert.match(high.body.error, /FRW 270,000/);

    const dear = await api(base, 'POST', '/api/listings', listing({ kind: 'rent', priceFrw: 0, rentPerDayFrw: 50000, depositFrw: 100000 }), seller);
    assert.equal(dear.status, 400);
    assert.match(dear.body.error, /a day is too high/);

    const hugeDeposit = await api(base, 'POST', '/api/listings', listing({ kind: 'rent', priceFrw: 0, rentPerDayFrw: 5000, depositFrw: 200000 }), seller);
    assert.equal(hugeDeposit.status, 400);

    // Donations have no price to check.
    await sell({ kind: 'donate', priceFrw: 900000, payoutPhone: undefined });
  });

  it('tells the app what a fair price looks like', async () => {
    const sale = await api(base, 'GET', '/api/pricing-guide?kind=sale&category=dining&condition=good');
    assert.equal(sale.status, 200);
    assert.equal(sale.body.guide.suggestedMinFrw, 18000);
    assert.equal(sale.body.guide.suggestedMaxFrw, 180000);
    assert.equal(sale.body.guide.maxFrw, 270000);
    assert.equal(sale.body.guide.feePercent, 5);

    const rent = await api(base, 'GET', '/api/pricing-guide?kind=rent&category=living_room&condition=new');
    assert.equal(rent.body.guide.depositRule.suggestedDays, 8);
    assert.equal(rent.body.guide.maxFrw, 18000);

    assert.equal((await api(base, 'GET', '/api/pricing-guide?kind=donate&category=dining&condition=good')).status, 400);
  });

  it('sale, seller delivers: buyer pays Ramba, seller accepts, delivers, buyer confirms, seller gets 95%', async () => {
    const item = await sell({ priceFrw: 100000, delivery: 'seller' });
    const placed = await order([{ productId: item.id, quantity: 1 }]);
    assert.equal(placed.totalFrw, 100000);
    const shipment = placed.shipments[0]!;
    assert.equal(shipment.status, 'awaiting_seller');
    assert.deepEqual(shipment.actions, ['cancel']);

    const sales = (await api(base, 'GET', '/api/sales', undefined, seller)).body.sales as any[];
    const sale = sales.find((s) => s.orderId === placed.id);
    assert.equal(sale.netFrw, 95000);
    assert.equal(sale.feeFrw, 5000);
    assert.equal(sale.buyer, null); // not shared until the seller accepts

    assert.equal((await step(placed.id, shipment.id, 'accept', buyer)).status, 409);
    assert.equal((await step(placed.id, shipment.id, 'accept', stranger)).status, 404);
    assert.equal((await step(placed.id, shipment.id, 'accept', seller)).status, 200);

    const accepted = (await api(base, 'GET', '/api/sales', undefined, seller)).body.sales.find((s: any) => s.orderId === placed.id);
    assert.equal(accepted.status, 'preparing');
    assert.equal(accepted.buyer.address, customer.address);

    assert.equal((await step(placed.id, shipment.id, 'received', buyer)).status, 409); // not shipped yet
    assert.equal((await step(placed.id, shipment.id, 'dispatch', seller)).status, 200);
    assert.equal((await step(placed.id, shipment.id, 'received', seller)).status, 409); // only the buyer confirms
    assert.equal((await step(placed.id, shipment.id, 'received', buyer)).status, 200);

    const payout = (await transfers()).find((t) => t.orderId === placed.id)!;
    assert.equal(payout.type, 'seller_payout');
    assert.equal(payout.netFrw, 95000);
    assert.equal(payout.feeFrw, 5000);
    assert.equal(payout.phone, '250788111222');
    assert.equal(payout.status, 'pending');

    const earnings = (await api(base, 'GET', '/api/earnings', undefined, seller)).body;
    assert.ok(earnings.pendingFrw >= 95000);
    assert.equal(earnings.feePercent, 5);

    // Nothing more can happen to a finished delivery.
    assert.equal((await step(placed.id, shipment.id, 'cancel', buyer)).status, 409);
  });

  it('sale, Ramba delivers: the seller cannot dispatch and the buyer address stays with Ramba', async () => {
    const item = await sell({ delivery: 'ramba' });
    const placed = await order([{ productId: item.id, quantity: 1 }]);
    const shipment = placed.shipments[0]!;
    await step(placed.id, shipment.id, 'accept', seller);

    const sale = (await api(base, 'GET', '/api/sales', undefined, seller)).body.sales.find((s: any) => s.orderId === placed.id);
    assert.equal(sale.status, 'ramba_arranging');
    assert.equal(sale.buyer, null);
    assert.deepEqual(sale.actions, []);
    assert.equal((await step(placed.id, shipment.id, 'dispatch', seller)).status, 409);

    assert.equal((await admin(base, 'POST', `/api/admin/orders/${placed.id}/shipments/${shipment.id}/dispatch`)).status, 200);
    assert.equal((await step(placed.id, shipment.id, 'received', buyer)).status, 200);
    assert.equal((await transfers()).find((t) => t.orderId === placed.id)?.netFrw, 95000);
  });

  it('only people who received an item can review it, and ratings show on the listing', async () => {
    const item = await sell({ priceFrw: 60000, delivery: 'seller', title: 'Reading armchair' });
    const none = await api(base, 'POST', `/api/listings/${item.id}/reviews`, { rating: 5 }, buyer);
    assert.equal(none.status, 403); // has not bought it

    const placed = await order([{ productId: item.id, quantity: 1 }]);
    const id = placed.shipments[0]!.id;
    await step(placed.id, id, 'accept', seller);
    await step(placed.id, id, 'dispatch', seller);
    assert.equal((await api(base, 'POST', `/api/listings/${item.id}/reviews`, { rating: 5 }, buyer)).status, 403); // not delivered yet
    await step(placed.id, id, 'received', buyer);

    assert.equal((await api(base, 'POST', `/api/listings/${item.id}/reviews`, { rating: 9 }, buyer)).status, 400);
    const ok = await api(base, 'POST', `/api/listings/${item.id}/reviews`, { rating: 4, comment: 'Solid and comfortable.' }, buyer);
    assert.equal(ok.status, 201);
    // Rating again edits the same review instead of adding a second one.
    await api(base, 'POST', `/api/listings/${item.id}/reviews`, { rating: 5, comment: 'Even better after a week.' }, buyer);

    const list = await api(base, 'GET', `/api/listings/${item.id}/reviews`);
    assert.equal(list.body.count, 1);
    assert.equal(list.body.average, 5);
    assert.equal(list.body.reviews[0].name, 'Buyer');
    assert.equal(list.body.reviews[0].verified, true);
    const shown = (await api(base, 'GET', `/api/listings/${item.id}`)).body.listing;
    assert.equal(shown.rating, 5);
    assert.equal(shown.reviewCount, 1);
  });

  it('keeps the delivery address for next time and sends order updates to buyer and seller', async () => {
    const item = await sell({ priceFrw: 25000, delivery: 'seller', title: 'Shoe rack' });
    const placed = await order([{ productId: item.id, quantity: 1 }]);
    const me = (await api(base, 'GET', '/api/me', undefined, buyer)).body.user;
    assert.equal(me.address, customer.address);

    const id = placed.shipments[0]!.id;
    await step(placed.id, id, 'accept', seller);
    await step(placed.id, id, 'dispatch', seller);

    const mine = (await api(base, 'GET', '/api/notifications', undefined, buyer)).body.notifications as any[];
    const titles = mine.filter((n) => n.orderId === placed.id).map((n) => n.title);
    assert.ok(titles.includes('On its way'));
    assert.ok(titles.includes('Order confirmed'));
    assert.ok(titles.includes('Payment received'));

    const theirs = (await api(base, 'GET', '/api/notifications', undefined, seller)).body.notifications as any[];
    assert.ok(theirs.some((n) => n.orderId === placed.id && n.title === 'New order' && n.role === 'seller'));
    assert.equal((await api(base, 'GET', '/api/notifications')).status, 401);
  });

  it('sets the rental deposit for the seller when they only give a daily price', async () => {
    const item = await sell({ kind: 'rent', priceFrw: 0, rentPerDayFrw: 5000, depositFrw: 0 });
    const saved = (await api(base, 'GET', `/api/listings/${item.id}`)).body.listing;
    assert.equal(saved.depositFrw, 40000); // 8 days of rent
  });

  it('a declined sale refunds the buyer in full and puts the item back', async () => {
    const item = await sell({ priceFrw: 40000 });
    const placed = await order([{ productId: item.id, quantity: 1 }]);
    const stock = async () => (await api(base, 'GET', `/api/listings/${item.id}`)).body.listing.available;
    assert.equal(await stock(), false); // reserved while the order is open

    assert.equal((await step(placed.id, placed.shipments[0]!.id, 'decline', seller)).status, 200);
    assert.equal(await stock(), true);
    const refund = (await transfers()).find((t) => t.orderId === placed.id)!;
    assert.equal(refund.type, 'refund');
    assert.equal(refund.netFrw, 40000);
    assert.equal(refund.phone, '250788123456');
    const mine = (await api(base, 'GET', `/api/orders/${placed.id}`, undefined, buyer)).body;
    assert.equal(mine.status, 'cancelled');
  });

  it('the buyer can cancel before it ships, but not after', async () => {
    const item = await sell({ priceFrw: 30000 });
    const placed = await order([{ productId: item.id, quantity: 1 }]);
    const id = placed.shipments[0]!.id;
    await step(placed.id, id, 'accept', seller);
    await step(placed.id, id, 'dispatch', seller);
    assert.equal((await step(placed.id, id, 'cancel', buyer)).status, 409);
  });

  it('nobody can buy the last one twice, or their own item', async () => {
    const item = await sell({ priceFrw: 20000, quantity: 1 });
    const first = await api(base, 'POST', '/api/orders', { items: [{ productId: item.id, quantity: 1 }], customer, paymentMethod: 'momo' }, buyer);
    assert.equal(first.status, 201);
    const second = await api(base, 'POST', '/api/orders', { items: [{ productId: item.id, quantity: 1 }], customer, paymentMethod: 'momo' }, stranger);
    assert.equal(second.status, 400);
    const own = await sell({ priceFrw: 20000 });
    const mine = await api(base, 'POST', '/api/orders', { items: [{ productId: own.id, quantity: 1 }], customer, paymentMethod: 'momo' }, seller);
    assert.equal(mine.status, 400);
  });

  it('rent: deposit is held, fee minus 5% goes to the seller, deposit goes back on return', async () => {
    const item = await sell({ kind: 'rent', priceFrw: 0, rentPerDayFrw: 5000, depositFrw: 20000, delivery: 'seller' });
    const noDays = await api(base, 'POST', '/api/orders', { items: [{ productId: item.id, quantity: 1 }], customer, paymentMethod: 'momo' }, buyer);
    assert.equal(noDays.status, 400); // not for sale

    const placed = await order([{ productId: item.id, quantity: 1, rentDays: 3 }]);
    assert.equal(placed.totalFrw, 15000 + 20000);
    const id = placed.shipments[0]!.id;
    await step(placed.id, id, 'accept', seller);
    await step(placed.id, id, 'dispatch', seller);
    assert.equal((await step(placed.id, id, 'received', buyer)).status, 200);

    const rented = (await api(base, 'GET', `/api/orders/${placed.id}`, undefined, buyer)).body.shipments[0];
    assert.equal(rented.status, 'with_renter');
    assert.ok(rented.rentEndsAt);
    assert.equal((await transfers()).filter((t) => t.orderId === placed.id).length, 0); // nothing paid out until it is back

    assert.equal((await step(placed.id, id, 'returned', buyer)).status, 409);
    assert.equal((await step(placed.id, id, 'returned', seller)).status, 200);

    const sent = (await transfers()).filter((t) => t.orderId === placed.id);
    const payout = sent.find((t) => t.type === 'seller_payout')!;
    const deposit = sent.find((t) => t.type === 'refund')!;
    assert.equal(payout.grossFrw, 15000);
    assert.equal(payout.netFrw, 14250);
    assert.equal(deposit.netFrw, 20000);
    assert.equal((await api(base, 'GET', `/api/listings/${item.id}`)).body.listing.available, true); // back in stock
  });

  it('donations: anyone can give, only registered organisations can claim', async () => {
    const gift = await sell({ kind: 'donate', priceFrw: 0, payoutPhone: undefined, delivery: 'seller', title: 'Old school desks' });
    const claim = { phone: '0788555000', address: 'GS Kicukiro, KK 3 Rd' };

    const asPerson = await api(base, 'POST', `/api/listings/${gift.id}/claim`, claim, buyer);
    assert.equal(asPerson.status, 403);
    assert.equal(asPerson.body.code, 'not_organisation');

    const buying = await api(base, 'POST', '/api/orders', { items: [{ productId: gift.id, quantity: 1 }], customer, paymentMethod: 'momo' }, buyer);
    assert.equal(buying.status, 400);

    assert.equal((await api(base, 'POST', '/api/org/register', { name: 'GS Kicukiro', kind: 'school' }, buyer)).status, 200);
    assert.equal((await api(base, 'GET', '/api/me', undefined, buyer)).body.user.org.status, 'verified');

    const claimed = await api(base, 'POST', `/api/listings/${gift.id}/claim`, claim, buyer);
    assert.equal(claimed.status, 201, JSON.stringify(claimed.body));
    assert.equal(claimed.body.totalFrw, 0);
    assert.equal(claimed.body.paymentMethod, 'donation');
    assert.equal(claimed.body.shipments[0].status, 'awaiting_seller');

    // Taken: a second organisation cannot claim it.
    await api(base, 'POST', '/api/org/register', { name: 'Hope NGO', kind: 'ngo' }, stranger);
    assert.equal((await api(base, 'POST', `/api/listings/${gift.id}/claim`, claim, stranger)).status, 400);

    const id = claimed.body.shipments[0].id as string;
    await step(claimed.body.id, id, 'accept', seller);
    await step(claimed.body.id, id, 'dispatch', seller);
    assert.equal((await step(claimed.body.id, id, 'received', buyer)).status, 200);
    assert.equal((await transfers()).filter((t) => t.orderId === claimed.body.id).length, 0); // free, nothing to pay out
  });

  it('organisations that need approval cannot claim until Ramba approves them', async () => {
    const gift = await sell({ kind: 'donate', priceFrw: 0, payoutPhone: undefined });
    const org = await signUp(base, 'church@gmail.com', 'Church Admin');
    const { config } = await import('../src/config.js');
    config.market.autoVerifyOrgs = false;
    try {
      await api(base, 'POST', '/api/org/register', { name: 'Grace Church', kind: 'church' }, org);
    } finally {
      config.market.autoVerifyOrgs = true;
    }
    const claim = { phone: '0788555000', address: 'Remera' };
    const early = await api(base, 'POST', `/api/listings/${gift.id}/claim`, claim, org);
    assert.equal(early.status, 403);
    assert.equal(early.body.code, 'org_pending');

    assert.equal((await api(base, 'POST', '/api/admin/orgs/x/verify')).status, 403);
    const overview = (await admin(base, 'GET', '/api/admin/overview')).body;
    const userId = overview.organisationsToApprove.find((o: any) => o.name === 'Grace Church').userId;
    assert.equal((await admin(base, 'POST', `/api/admin/orgs/${userId}/verify`)).status, 200);
    assert.equal((await api(base, 'POST', `/api/listings/${gift.id}/claim`, claim, org)).status, 201);
  });

  it('only the owner can remove a listing', async () => {
    const item = await sell();
    assert.equal((await api(base, 'POST', `/api/listings/${item.id}/remove`, {}, stranger)).status, 404);
    assert.equal((await api(base, 'POST', `/api/listings/${item.id}/remove`, {}, seller)).status, 200);
    assert.equal((await api(base, 'GET', `/api/listings/${item.id}`)).status, 404);
  });

  it('keeps admin tools locked without the key', async () => {
    assert.equal((await api(base, 'GET', '/api/admin/overview')).status, 403);
    assert.equal((await api(base, 'GET', '/api/admin/overview', undefined, seller)).status, 403);
    assert.equal((await admin(base, 'GET', '/api/admin/overview')).status, 200);
  });

  it('accepts real photos only and serves them back', async () => {
    const png = Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), Buffer.alloc(200, 1)]);
    const good = await api(base, 'POST', '/api/uploads', { data: png.toString('base64') }, seller);
    assert.equal(good.status, 201);
    const served = await fetch(`${base}${good.body.url}`);
    assert.equal(served.status, 200);
    assert.deepEqual(Buffer.from(await served.arrayBuffer()), png);
    assert.ok(uploadsDir.length > 0);

    const bad = await api(base, 'POST', '/api/uploads', { data: Buffer.from('<script>alert(1)</script>'.repeat(10)).toString('base64') }, seller);
    assert.equal(bad.status, 400);
    assert.equal((await api(base, 'POST', '/api/uploads', { data: png.toString('base64') })).status, 401);

    const item = await sell({ photos: [good.body.url] });
    assert.deepEqual((await api(base, 'GET', `/api/listings/${item.id}`)).body.listing.photos, [good.body.url]);
    const fake = await api(base, 'POST', '/api/listings', listing({ photos: ['/uploads/ffffffffffffffffffffffffffffffff.png'] }), seller);
    assert.equal(fake.status, 400);
  });
});
