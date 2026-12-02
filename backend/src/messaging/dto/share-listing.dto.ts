import { IsOptional, IsString, IsUUID, Matches, MaxLength } from 'class-validator';

export class ShareListingDto {
  @IsUUID()
  clientMessageId!: string;

  @IsUUID()
  listingId!: string;

  @IsOptional()
  @IsString()
  @MaxLength(2000)
  @Matches(/^[^\u0000]*$/u, { message: 'Message contains an invalid character' })
  body?: string;
}
