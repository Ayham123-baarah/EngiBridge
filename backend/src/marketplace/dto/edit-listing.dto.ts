import { ArrayMaxSize, ArrayUnique, IsArray, IsInt, Matches, Max, Min, ValidateIf } from 'class-validator';
import { CreateListingDto } from './create-listing.dto.js';
import { IMAGE_NAME, MAX_IMAGES } from '../listing-images.js';

export class ListingRevisionDto {
  @IsInt() @Min(0)
  revision!: number;
}

export class ListingStockDto extends ListingRevisionDto {
  @IsInt() @Min(0) @Max(10000)
  quantityAvailable!: number;
}

export class EditListingDto extends CreateListingDto {
  @IsInt() @Min(0)
  revision!: number;

  // Omit to retain all existing photos; send [] to remove them.
  @ValidateIf((_object, value) => value !== undefined)
  @IsArray() @ArrayMaxSize(MAX_IMAGES) @ArrayUnique()
  @Matches(IMAGE_NAME, { each: true })
  retainImageFiles?: string[];

  // Permutation of retained photos followed by newly uploaded photos.
  @ValidateIf((_object, value) => value !== undefined)
  @IsArray() @ArrayMaxSize(MAX_IMAGES) @ArrayUnique() @IsInt({ each: true }) @Min(0, { each: true })
  photoOrder?: number[];
}
