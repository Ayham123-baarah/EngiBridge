import { IsEnum, IsInt, IsOptional, IsString, MaxLength, Min } from 'class-validator';
import { ListingStatus } from '../../generated/prisma/client.js';

export class ReviewListingDto {
  @IsInt() @Min(0)
  revision!: number;

  @IsEnum(ListingStatus)
  status!: ListingStatus;

  @IsOptional() @IsString() @MaxLength(1000)
  rejectionReason?: string;
}
