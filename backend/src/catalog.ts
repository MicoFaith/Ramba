/**
 * Prices live on the server so a customer can never change what they pay.
 * Keep this list in step with lib/data/products.dart in the app (later this
 * moves into a database).
 */
export interface CatalogItem {
  id: string;
  name: string;
  priceFrw: number;
}

export const catalog: readonly CatalogItem[] = [
  { id: 'lamu-armchair', name: 'Lamu Armchair', priceFrw: 120000 },
  { id: 'kivu-sideboard', name: 'Kivu Sideboard', priceFrw: 250000 },
  { id: 'nyungwe-coffee-table', name: 'Nyungwe Coffee Table', priceFrw: 85000 },
  { id: 'gisenyi-sofa', name: 'Gisenyi Sofa', priceFrw: 340000 },
  { id: 'huye-bed-frame', name: 'Huye Bed Frame', priceFrw: 310000 },
  { id: 'nyabarongo-bedside-table', name: 'Nyabarongo Bedside Table', priceFrw: 55000 },
  { id: 'karisimbi-dresser', name: 'Karisimbi Dresser', priceFrw: 220000 },
  { id: 'akagera-table', name: 'Akagera Table', priceFrw: 195000 },
  { id: 'rubavu-chair', name: 'Rubavu Chair', priceFrw: 45000 },
  { id: 'muhazi-bench', name: 'Muhazi Bench', priceFrw: 90000 },
  { id: 'musanze-wardrobe', name: 'Musanze Wardrobe', priceFrw: 280000 },
  { id: 'ruhondo-bookshelf', name: 'Ruhondo Bookshelf', priceFrw: 95000 },
];

export function findItem(id: string): CatalogItem | undefined {
  return catalog.find((item) => item.id === id);
}
