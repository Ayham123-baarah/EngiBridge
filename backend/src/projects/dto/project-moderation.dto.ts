import { IsIn, IsString, MaxLength, ValidateIf } from 'class-validator';
import { ProjectListQuery, ProjectRevisionDto } from './project.dto.js';

export class ModerationListQuery extends ProjectListQuery {
  @ValidateIf((_object, value) => value !== undefined)
  @IsIn(['PENDING', 'APPROVED', 'REJECTED'])
  status?: 'PENDING' | 'APPROVED' | 'REJECTED';
}

export class ReviewProjectDto extends ProjectRevisionDto {
  @IsIn(['APPROVED', 'REJECTED'])
  status!: 'APPROVED' | 'REJECTED';

  @ValidateIf((object, value) => object.status === 'REJECTED' || value !== undefined)
  @IsString() @MaxLength(500)
  rejectionReason?: string;
}

export class ArchiveProjectDto extends ProjectRevisionDto {
  @IsString() @MaxLength(500)
  reason!: string;
}

export class RestoreProjectDto extends ProjectRevisionDto {
  @IsString() @MaxLength(500)
  reason!: string;
}
