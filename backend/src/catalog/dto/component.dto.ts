import {
  IsBoolean, IsInt, IsNotEmpty, IsNumber, IsOptional,
  IsString, IsUrl, Max, MaxLength, Min,
} from 'class-validator';

export class CreateComponentDto {
  @IsString() @IsNotEmpty() @MaxLength(120) id!: string;
  @IsString() @IsNotEmpty() @MaxLength(200) name!: string;
  @IsOptional() @IsInt() @Min(1) categoryId?: number | null;
  @IsOptional() @IsInt() @Min(1) subcategoryId?: number | null;
  @IsOptional() @IsNumber({ maxDecimalPlaces: 2 }) @Min(0) @Max(9999999999.99)
  priceNis?: number | null;
  @IsOptional() @IsUrl({ require_protocol: true, protocols: ['https'] })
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
  @IsOptional() @IsUrl({ require_protocol: true, protocols: ['https'] })
  imageUrl?: string | null;
  @IsOptional() @IsString() @MaxLength(5000) description?: string;
  @IsOptional() @IsString() @MaxLength(200) supplierName?: string;
  @IsOptional() @IsUrl({ require_protocol: true, protocols: ['https'] })
  supplierProductUrl?: string | null;
  @IsOptional() @IsBoolean() featured?: boolean;
}
