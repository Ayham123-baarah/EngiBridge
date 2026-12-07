import { IsIn, IsString, Matches, MaxLength } from 'class-validator';
import { ProjectRevisionDto } from './project.dto.js';

export class AddYouTubeDto extends ProjectRevisionDto {
  @IsString() @MaxLength(2048)
  url!: string;
}

export class AddResourceLinkDto extends ProjectRevisionDto {
  @IsIn(['SOURCE_CODE', 'CIRCUIT_DIAGRAM', 'PCB_DESIGN', 'LINK', 'PDF'])
  type!: 'SOURCE_CODE' | 'CIRCUIT_DIAGRAM' | 'PCB_DESIGN' | 'LINK' | 'PDF';

  @IsString() @MaxLength(160) @Matches(/\S/)
  title!: string;

  @IsString() @MaxLength(2048)
  url!: string;
}

export class UploadPdfDto extends ProjectRevisionDto {
  @IsIn(['PDF', 'CIRCUIT_DIAGRAM', 'PCB_DESIGN'])
  type!: 'PDF' | 'CIRCUIT_DIAGRAM' | 'PCB_DESIGN';

  @IsString() @MaxLength(160) @Matches(/\S/)
  title!: string;
}
