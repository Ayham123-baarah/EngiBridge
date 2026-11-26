import {
  IsBoolean, IsInt, IsNotEmpty, IsNumber, IsOptional,
  IsString, IsUrl, Max, MaxLength, Min, ValidateBy, isURL,
} from 'class-validator';

function IsCatalogImage() {
  return ValidateBy({
    name: 'isCatalogImage',
    validator: {
      validate(value: unknown) {
        return typeof value === 'string' &&
          (/^\/media\/catalog\/[a-f0-9]{64}\.(webp|png|jpg|jpeg|gif)$/.test(value) ||
            isURL(value, { require_protocol: true, protocols: ['https'] }));
      },
      defaultMessage: () => 'imageUrl must be an HTTPS URL or a valid catalog media path',
    },
  });
}

export class CreateComponentDto {
  @IsString() @IsNotEmpty() @MaxLength(120) id!: string;
  @IsString() @IsNotEmpty() @MaxLength(200) name!: string;
  @IsOptional() @IsInt() @Min(1) categoryId?: number | null;
  @IsOptional() @IsInt() @Min(1) subcategoryId?: number | null;
  @IsOptional() @IsNumber({ maxDecimalPlaces: 2 }) @Min(0) @Max(9999999999.99)
  priceNis?: number | null;
  @IsOptional() @IsCatalogImage()
  imageUrl?: string | null;
  @IsOptional() @IsString() @MaxLength(5000) description?: string;
  @IsOptional() @IsString() @MaxLength(200) supplierName?: string;
  @IsOptional() @IsUrl({ require_protocol: true, protocols: ['https'] })
  supplierProductUrl?: string | null;
  @IsOptional() @IsBoolean() featured?: boolean;
}
export class UpdateComponentDto {
  @IsOptional() @IsString() @IsNotEmpty() @MaxLength(200) name?: string;
  @IsOptional() @IsInt() @Min(1) categoryId?: number | null;
  @IsOptional() @IsInt() @Min(1) subcategoryId?: number | null;
  @IsOptional() @IsNumber({ maxDecimalPlaces: 2 }) @Min(0) @Max(9999999999.99)
  priceNis?: number | null;
  @IsOptional() @IsCatalogImage()
  imageUrl?: string | null;
  @IsOptional() @IsString() @MaxLength(5000) description?: string;
  @IsOptional() @IsString() @MaxLength(200) supplierName?: string;
  @IsOptional() @IsUrl({ require_protocol: true, protocols: ['https'] })
  supplierProductUrl?: string | null;
  @IsOptional() @IsBoolean() featured?: boolean;
}
