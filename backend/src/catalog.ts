import type { Category, Listing, ListingStore } from './store.js';

/**
 * The items Ramba sells and rents itself. They are copied into the listings the first time the
 * server starts, so customers' orders are priced from listings like everything else.
 * (Keep the ids in step with lib/data/products.dart, which has their photos.)
 */
interface Seed {
  id: string;
  name: string;
  category: Category;
  /** Each item is for one thing only. Defaults to selling. */
  kind?: 'sale' | 'rent' | 'donate';
  priceFrw: number;
  description: string;
  rentPerDayFrw?: number;
  depositFrw?: number;
  quantity?: number;
}

export const seeds: readonly Seed[] = [
  {
    id: 'lamu-armchair',
    name: 'Lamu Armchair',
    category: 'living_room',
    priceFrw: 120000,
    quantity: 4,
    description: 'A deep, soft armchair in green upholstery on slim legs.',
  },
  {
    id: 'kivu-sideboard',
    name: 'Kivu Sideboard',
    category: 'storage',
    priceFrw: 250000,
    description: 'A solid wood sideboard with woven rattan doors and two roomy shelves.',
  },
  {
    id: 'nyungwe-coffee-table',
    name: 'Nyungwe Coffee Table',
    category: 'living_room',
    kind: 'rent',
    priceFrw: 0,
    rentPerDayFrw: 4000,
    depositFrw: 30000,
    quantity: 6,
    description: 'A low wooden coffee table with a lower shelf.',
  },
  {
    id: 'gisenyi-sofa',
    name: 'Gisenyi Sofa',
    category: 'living_room',
    kind: 'rent',
    priceFrw: 0,
    rentPerDayFrw: 12000,
    depositFrw: 100000,
    quantity: 3,
    description: 'A three-seat sofa with a washable linen cover.',
  },
  {
    id: 'huye-bed-frame',
    name: 'Huye Bed Frame',
    category: 'bedroom',
    priceFrw: 310000,
    description: 'A double bed frame in light oak with a slatted headboard.',
  },
  {
    id: 'nyabarongo-bedside-table',
    name: 'Nyabarongo Bedside Table',
    category: 'bedroom',
    priceFrw: 55000,
    description: 'A small bedside table with one drawer.',
  },
  {
    id: 'karisimbi-dresser',
    name: 'Karisimbi Dresser',
    category: 'bedroom',
    priceFrw: 220000,
    description: 'A wide six-drawer dresser in light oak.',
  },
  {
    id: 'akagera-table',
    name: 'Akagera Table',
    category: 'dining',
    kind: 'rent',
    priceFrw: 0,
    rentPerDayFrw: 8000,
    depositFrw: 60000,
    quantity: 5,
    description: 'A solid oak dining table that seats four to six people.',
  },
  {
    id: 'rubavu-chair',
    name: 'Rubavu Chair',
    category: 'dining',
    priceFrw: 45000,
    quantity: 40,
    description: 'A light oak dining chair with a curved back and woven seat.',
  },
  {
    id: 'muhazi-bench',
    name: 'Muhazi Bench',
    category: 'dining',
    priceFrw: 90000,
    quantity: 8,
    description: 'A long white-framed bench with a padded seat.',
  },
  {
    id: 'musanze-wardrobe',
    name: 'Musanze Wardrobe',
    category: 'storage',
    priceFrw: 280000,
    description: 'A tall two-door wardrobe with a hanging rail and shelves.',
  },
  {
    id: 'ruhondo-bookshelf',
    name: 'Ruhondo Bookshelf',
    category: 'storage',
    priceFrw: 95000,
    description: 'An open five-shelf bookcase in oak.',
  },

  // ---- living room
  {
    id: 'kigali-tv-stand',
    name: 'Kigali TV Stand',
    category: 'living_room',
    priceFrw: 65000,
    quantity: 8,
    description: 'A low wooden TV stand with two open shelves and a cable hole. Fits TVs up to 50 inches.',
  },
  {
    id: 'nyamirambo-rug',
    name: 'Nyamirambo Woven Rug',
    category: 'living_room',
    priceFrw: 35000,
    quantity: 12,
    description: 'A hand-woven floor rug, 2 by 3 metres. Warm underfoot and easy to shake clean.',
  },
  {
    id: 'rusizi-side-table',
    name: 'Rusizi Side Table',
    category: 'living_room',
    priceFrw: 40000,
    quantity: 10,
    description: 'A small round side table that sits beside a sofa. Holds a lamp and a cup of tea.',
  },

  // ---- bedroom
  {
    id: 'gasabo-mattress',
    name: 'Gasabo Foam Mattress',
    category: 'bedroom',
    priceFrw: 120000,
    quantity: 10,
    description: 'A queen-size foam mattress, 15 cm thick, with a washable cover. Firm and comfortable.',
  },
  {
    id: 'kicukiro-bunk-bed',
    name: 'Kicukiro Bunk Bed',
    category: 'bedroom',
    priceFrw: 260000,
    quantity: 4,
    description: 'A strong steel bunk bed with a ladder and safety rail. Sleeps two children. Mattresses sold separately.',
  },

  // ---- dining
  {
    id: 'bugesera-dining-set',
    name: 'Bugesera Dining Set',
    category: 'dining',
    priceFrw: 220000,
    quantity: 3,
    description: 'A dining table with six matching chairs. Seats the whole family.',
  },
  {
    id: 'rwamagana-bar-stool',
    name: 'Rwamagana Bar Stool',
    category: 'dining',
    priceFrw: 30000,
    quantity: 16,
    description: 'A tall wooden stool with a footrest. Good for kitchen counters and bars.',
  },

  // ---- storage
  {
    id: 'kayonza-filing-cabinet',
    name: 'Kayonza Filing Cabinet',
    category: 'storage',
    priceFrw: 95000,
    quantity: 6,
    description: 'A four-drawer steel filing cabinet with a lock. Keeps office papers safe and tidy.',
  },
  {
    id: 'nyanza-shoe-rack',
    name: 'Nyanza Shoe Rack',
    category: 'storage',
    priceFrw: 25000,
    quantity: 20,
    description: 'A slim wooden shoe rack with four tiers. Holds about eight pairs by the door.',
  },
  {
    id: 'muhanga-kitchen-cabinet',
    name: 'Muhanga Kitchen Cabinet',
    category: 'storage',
    priceFrw: 150000,
    quantity: 4,
    description: 'A tall kitchen cabinet with two doors and three shelves for plates, pots and food.',
  },

  // ---- equipment: school and office
  {
    id: 'huye-school-desk',
    name: 'Huye School Desk Set',
    category: 'equipment',
    priceFrw: 45000,
    quantity: 30,
    description: 'A desk and bench for two students. Strong wood and steel, used in many schools.',
  },
  {
    id: 'nyarugenge-office-desk',
    name: 'Nyarugenge Office Desk',
    category: 'equipment',
    priceFrw: 130000,
    quantity: 6,
    description: 'A wide office desk with three drawers. Room for a laptop, papers and a lamp.',
  },
  {
    id: 'gisozi-office-chair',
    name: 'Gisozi Office Chair',
    category: 'equipment',
    priceFrw: 70000,
    quantity: 10,
    description: 'A comfortable swivel office chair with a back rest and adjustable height.',
  },

  // ---- equipment: rent it for the day
  {
    id: 'event-chairs',
    name: 'Event Chairs (each)',
    category: 'equipment',
    kind: 'rent',
    priceFrw: 0,
    rentPerDayFrw: 500,
    depositFrw: 3000,
    quantity: 150,
    description: 'Stackable plastic chairs for weddings, meetings and parties. Rent as many as you need.',
  },
  {
    id: 'banquet-table',
    name: 'Banquet Table',
    category: 'equipment',
    kind: 'rent',
    priceFrw: 0,
    rentPerDayFrw: 3000,
    depositFrw: 20000,
    quantity: 25,
    description: 'A folding banquet table that seats eight. Easy to carry and set up.',
  },
  {
    id: 'canopy-tent',
    name: 'Canopy Tent 3 x 3 m',
    category: 'equipment',
    kind: 'rent',
    priceFrw: 0,
    rentPerDayFrw: 15000,
    depositFrw: 80000,
    quantity: 8,
    description: 'A steel-frame event tent with a waterproof roof. Shades about twenty people.',
  },
  {
    id: 'pa-speaker',
    name: 'PA Speaker System',
    category: 'equipment',
    kind: 'rent',
    priceFrw: 0,
    rentPerDayFrw: 25000,
    depositFrw: 150000,
    quantity: 3,
    description: 'Two speakers, a microphone and a small mixer. Loud and clear for events up to 150 people.',
  },

  // ---- free for organisations
  {
    id: 'donated-school-chairs',
    name: 'Used School Chairs',
    category: 'equipment',
    kind: 'donate',
    priceFrw: 0,
    quantity: 12,
    description: 'Sturdy chairs given by a school that upgraded. Free for schools, churches and charities.',
  },
  {
    id: 'donated-wooden-desks',
    name: 'Old Wooden Desks',
    category: 'equipment',
    kind: 'donate',
    priceFrw: 0,
    quantity: 6,
    description: 'Wooden desks with a few marks but plenty of life left. Free for organisations that can use them.',
  },
];

/**
 * Adds Ramba's own items, and tidies older data. Safe to call on every start.
 * Ramba's items keep their stock but follow the catalog above for kind and price.
 * Any listing that was saved as "buy or rent" becomes sale only.
 */
export async function seedListings(store: ListingStore): Promise<void> {
  const now = new Date().toISOString();
  for (const old of await store.all()) {
    const seed = seeds.find((s) => s.id === old.id);
    if (seed && old.sellerId === 'ramba') {
      const kind = seed.kind ?? 'sale';
      const fixed = {
        ...old,
        kind,
        priceFrw: seed.priceFrw,
        rentPerDayFrw: seed.rentPerDayFrw ?? 0,
        depositFrw: seed.depositFrw ?? 0,
      };
      if (JSON.stringify(fixed) !== JSON.stringify(old)) await store.put(fixed);
    } else if (old.kind === 'sale' && old.rentPerDayFrw > 0) {
      await store.put({ ...old, rentPerDayFrw: 0, depositFrw: 0 });
    }
  }
  for (const seed of seeds) {
    if (await store.get(seed.id)) continue;
    const listing: Listing = {
      id: seed.id,
      sellerId: 'ramba',
      sellerName: 'Ramba',
      kind: seed.kind ?? 'sale',
      title: seed.name,
      description: seed.description,
      category: seed.category,
      condition: 'good',
      priceFrw: seed.priceFrw,
      rentPerDayFrw: seed.rentPerDayFrw ?? 0,
      depositFrw: seed.depositFrw ?? 0,
      delivery: 'ramba',
      district: 'Kigali',
      pickupAddress: 'Ramba warehouse',
      photos: [],
      quantity: seed.quantity ?? 10,
      status: 'active',
      createdAt: now,
    };
    await store.put(listing);
  }
}
