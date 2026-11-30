import { config } from './config.js';
import { allowedActions, figures, type Actor } from './market.js';
import type { Listing, Order, Shipment } from './store.js';

/** What the app may see of a listing. The pickup address stays private. */
export interface Rating {
  average: number;
  count: number;
}

export function publicListing(listing: Listing, viewerId?: string, rating?: Rating) {
  return {
    id: listing.id,
    kind: listing.kind,
    title: listing.title,
    description: listing.description,
    category: listing.category,
    condition: listing.condition,
    priceFrw: listing.priceFrw,
    rentPerDayFrw: listing.rentPerDayFrw,
    depositFrw: listing.depositFrw,
    delivery: listing.delivery,
    district: listing.district,
    photos: listing.photos,
    quantity: listing.quantity,
    available: listing.quantity > 0 && listing.status === 'active',
    sellerName: listing.sellerName,
    isMine: !!viewerId && listing.sellerId === viewerId,
    createdAt: listing.createdAt,
    rating: rating?.average ?? 0,
    reviewCount: rating?.count ?? 0,
  };
}

function shipmentView(order: Order, shipment: Shipment, actor: Actor) {
  return {
    id: shipment.id,
    sellerName: shipment.sellerName,
    deliveryBy: shipment.deliveryBy,
    status: shipment.status,
    lineIndexes: shipment.lineIndexes,
    rentEndsAt: shipment.rentEndsAt ?? null,
    note: shipment.note ?? null,
    updatedAt: shipment.updatedAt,
    history: shipment.history,
    actions: allowedActions(order, shipment, actor),
  };
}

/** The customer's view of an order. */
export function publicOrder(order: Order, viewerId?: string) {
  const actor: Actor = { kind: 'user', id: viewerId ?? '' };
  return {
    id: order.id,
    status: order.status,
    totalFrw: order.totalFrw,
    paymentMethod: order.paymentMethod,
    itemCount: order.lines.reduce((sum, line) => sum + line.quantity, 0),
    reason: order.momo?.reason ?? null,
    mode: config.mode,
    createdAt: order.createdAt,
    lines: order.lines.map((line) => ({
      productId: line.productId,
      name: line.name,
      quantity: line.quantity,
      unitPriceFrw: line.unitPriceFrw,
      mode: line.mode ?? 'buy',
      rentDays: line.rentDays ?? null,
      depositFrw: line.depositFrw ?? 0,
      sellerName: line.sellerName ?? 'Ramba',
      photo: line.photo ?? null,
    })),
    customer: order.customer,
    shipments: (order.shipments ?? []).map((shipment) => shipmentView(order, shipment, actor)),
  };
}

/** A seller's view of one delivery they must make. The customer's details are shared only when the seller delivers. */
export function publicSale(order: Order, shipment: Shipment, sellerId: string) {
  const money = figures(order, shipment);
  const shareBuyer =
    shipment.deliveryBy === 'seller' &&
    ['preparing', 'on_the_way', 'with_renter', 'completed'].includes(shipment.status);
  return {
    orderId: order.id,
    shipmentId: shipment.id,
    status: shipment.status,
    deliveryBy: shipment.deliveryBy,
    createdAt: order.createdAt,
    updatedAt: shipment.updatedAt,
    rentEndsAt: shipment.rentEndsAt ?? null,
    isDonation: order.paymentMethod === 'donation',
    lines: shipment.lineIndexes.flatMap((index) => {
      const line = order.lines[index];
      return line
        ? [
            {
              productId: line.productId,
              name: line.name,
              quantity: line.quantity,
              unitPriceFrw: line.unitPriceFrw,
              mode: line.mode ?? 'buy',
              rentDays: line.rentDays ?? null,
              photo: line.photo ?? null,
            },
          ]
        : [];
    }),
    grossFrw: money.grossFrw,
    feeFrw: money.feeFrw,
    netFrw: money.netFrw,
    depositFrw: money.depositFrw,
    feePercent: shipment.sellerId === 'ramba' ? 0 : config.market.feePercent,
    buyer: shareBuyer ? order.customer : null,
    actions: allowedActions(order, shipment, { kind: 'user', id: sellerId }),
  };
}
