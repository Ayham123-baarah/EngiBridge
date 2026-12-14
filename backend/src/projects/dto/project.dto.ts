import { Type } from 'class-transformer';
import {
  ArrayMaxSize, IsArray, IsBoolean, IsEmail, IsEnum, IsInt, IsNumber, IsString,
  Matches, Max, MaxLength, Min, ValidateIf, IsUUID, IsOptional,
} from 'class-validator';
import { ProjectType } from '../../generated/prisma/client.js';

export class CreateProjectDto {
  @IsString() @MaxLength(160) @Matches(/\S/)
  title!: string;

  @IsEnum(ProjectType)
  type!: ProjectType;

  @IsInt() @Min(1) @Max(2147483647)
  categoryId!: number;

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(300)
  shortDescription?: string;

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(12000)
  description?: string;

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(5000)
  problem?: string;

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(5000)
  solution?: string;

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(120)
  university?: string;

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(120)
  processor?: string;

  @ValidateIf((_object, value) => value !== undefined)
  @IsArray() @ArrayMaxSize(30) @IsString({ each: true })
  @MaxLength(80, { each: true }) @Matches(/\S/, { each: true })
  technologies?: string[];

  @ValidateIf((_object, value) => value !== undefined && value !== null)
  @IsNumber({ maxDecimalPlaces: 2 }) @Min(0) @Max(9999999999.99)
  estimatedBuildCostIls?: number | null;
}

// The edit endpoint replaces the draft's metadata, not media or components.
export class EditProjectDto extends CreateProjectDto {
  @IsInt() @Min(0) @Max(2147483646)
  revision!: number;
}

export class ProjectRevisionDto {
  @IsInt() @Min(0) @Max(2147483646)
  revision!: number;
}

export class ProjectListQuery {
  @ValidateIf((_object, value) => value !== undefined)
  @Type(() => Number) @IsInt() @Min(1) @Max(500)
  page?: number;

  @ValidateIf((_object, value) => value !== undefined)
  @Type(() => Number) @IsInt() @Min(1) @Max(50)
  limit?: number;

  @ValidateIf((_object, value) => value !== undefined)
  @Type(() => Number) @IsInt() @Min(1) @Max(2147483647)
  categoryId?: number;

  @ValidateIf((_object, value) => value !== undefined)
  @IsEnum(ProjectType)
  type?: ProjectType;

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(160)
  q?: string;
}

export class SaveProjectDto {
  @IsBoolean()
  saved!: boolean;
}

export class InviteProjectMemberDto {
  @IsEmail() @MaxLength(254)
  email!: string;
}

export class RespondProjectInvitationDto {
  @IsBoolean()
  accept!: boolean;
}

export class LikeProjectDto {
  @IsBoolean()
  liked!: boolean;
}

export class ProjectLikesQuery {
  @ValidateIf((_object, value) => value !== undefined)
  @Type(() => Number) @IsInt() @Min(1) @Max(500)
  page?: number;
}

export class ProjectCommentDto {
  @IsString() @MaxLength(2000) @Matches(/\S/)
  body!: string;

  @IsOptional() @IsUUID()
  parentId?: string;
}

export class ProjectCommentQuery extends ProjectLikesQuery {
  @IsOptional() @IsUUID()
  parentId?: string;
}
