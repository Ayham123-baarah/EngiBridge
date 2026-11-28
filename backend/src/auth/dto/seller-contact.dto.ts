import { IsBoolean, IsString, Matches, ValidateIf } from 'class-validator';

export class SellerContactDto {
  @ValidateIf((_object, value) => value !== null)
  @IsString() @Matches(/^\+[1-9]\d{7,14}$/)
  whatsappNumber!: string | null;

  @IsBoolean()
  shareWhatsapp!: boolean;
}
