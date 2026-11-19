import { IsEnum, IsOptional, IsString, MaxLength } from 'class-validator';
import { ListingStatus } from '../../generated/prisma/client.js';

export class ReviewListingDto {
  @IsEnum(ListingStatus)
  status!: ListingStatus;

  @IsOptional() @IsString() @MaxLength(1000)
  rejectionReason?: string;
}
