import {
  IsIn, IsInt, IsNumber, IsOptional, IsString,
  Max, MaxLength, Min, MinLength, IsArray, ArrayMaxSize, Matches,
} from 'class-validator';

export class CreateListingDto {
  @IsString() @MinLength(5) @MaxLength(120)
  title!: string;
  @IsString() @MinLength(10) @MaxLength(5000)
  description!: string;
  @IsNumber({ maxDecimalPlaces: 2 }) @Min(0.01) @Max(9999999999.99)
  priceIls!: number;
  @IsInt() @Min(1) @Max(10000)
  quantityAvailable!: number;
  @IsString() @IsIn(['new', 'used'])
  itemCondition!: string;
  @IsInt() @Min(1)
  categoryId!: number;
  @IsOptional() @IsInt() @Min(1)
  subcategoryId?: number | null;
  @IsOptional() @IsArray() @ArrayMaxSize(30)
  @IsString({ each: true }) @MaxLength(250, { each: true })
  @Matches(/^\s*[^:\s][^:\r\n]*:\s*\S[^\r\n]*$/, { each: true })
  specifications?: string[];
}
