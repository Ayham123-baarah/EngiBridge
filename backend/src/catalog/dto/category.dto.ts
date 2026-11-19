import { IsInt, IsNotEmpty, IsOptional, IsString, MaxLength, Min } from 'class-validator';

export class CreateCategoryDto {
  @IsString() @IsNotEmpty() @MaxLength(120) name!: string;
  @IsOptional() @IsInt() sortOrder?: number;
}
export class CreateSubcategoryDto {
  @IsString() @IsNotEmpty() @MaxLength(120) name!: string;
  @IsInt() @Min(1) categoryId!: number;
}

export class UpdateCategoryDto {
  @IsOptional() @IsString() @IsNotEmpty() @MaxLength(120) name?: string;
  @IsOptional() @IsInt() sortOrder?: number;
}
export class UpdateSubcategoryDto {
  @IsOptional() @IsString() @IsNotEmpty() @MaxLength(120) name?: string;
}
