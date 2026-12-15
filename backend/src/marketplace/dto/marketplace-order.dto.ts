import { IsIn, IsInt, IsString, IsUUID, Matches, Max, Min } from 'class-validator';
import { orderActions, type OrderAction } from '../order-policy.js';

export class CreateMarketplaceOrderDto {
  @IsUUID()
  requestId!: string;

  @IsUUID()
  listingId!: string;

  @IsInt()
  @Min(1)
  @Max(10000)
  quantity!: number;

  @IsString()
  @Matches(/^\d{1,10}(\.\d{1,2})?$/)
  expectedUnitPriceIls!: string;
}

export class UpdateMarketplaceOrderDto {
  @IsIn([...orderActions])
  action!: OrderAction;
}
