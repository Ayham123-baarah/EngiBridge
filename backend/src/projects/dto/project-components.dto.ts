import { Type } from 'class-transformer';
import {
  ArrayMaxSize, IsArray, IsInt, IsString, IsUUID, Matches, Max, MaxLength,
  Min, ValidateIf, ValidateNested,
} from 'class-validator';
import { ProjectRevisionDto } from './project.dto.js';

export class ProjectComponentDto {
  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(160) @Matches(/\S/)
  componentName?: string;

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(200) @Matches(/\S/)
  catalogComponentId?: string;

  @ValidateIf((_object, value) => value !== undefined)
  @IsUUID()
  marketplaceListingId?: string;

  @IsInt() @Min(1) @Max(100000)
  quantity!: number;

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(500)
  notes?: string;
}

export class ReplaceProjectComponentsDto extends ProjectRevisionDto {
  @IsArray() @ArrayMaxSize(100)
  @ValidateNested({ each: true }) @Type(() => ProjectComponentDto)
  components!: ProjectComponentDto[];
}
