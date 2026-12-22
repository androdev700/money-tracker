import type { ComponentType } from 'react';
import type { ArtId } from '../../lib/art';
import { Drinks } from './Drinks';
import { Food } from './Food';
import { Fuel } from './Fuel';
import { Groceries } from './Groceries';
import { Health } from './Health';
import { Home } from './Home';
import type { ArtProps } from './parts';
import { Personal } from './Personal';
import { Shopping } from './Shopping';
import { Uncategorised } from './Uncategorised';
import { Vehicle } from './Vehicle';

export { Wallet } from './Wallet';

export const ART: Record<ArtId, ComponentType<ArtProps>> = {
  food: Food,
  groceries: Groceries,
  home: Home,
  vehicle: Vehicle,
  fuel: Fuel,
  shopping: Shopping,
  health: Health,
  personal: Personal,
  drinks: Drinks,
  uncategorised: Uncategorised,
};
