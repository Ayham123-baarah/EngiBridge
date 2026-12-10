import { ArrayMaxSize, IsArray, IsString, MaxLength, Matches, ValidateIf } from 'class-validator';

export class ProfileIdentityDto {
  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @Matches(/^[A-Za-z0-9][A-Za-z0-9._]{2,39}$/)
  username?: string;

  @IsString() @MaxLength(500)
  bio!: string;

  @IsString() @MaxLength(120)
  university!: string;

  @IsString() @MaxLength(120)
  major!: string;

  @IsArray() @ArrayMaxSize(12) @IsString({ each: true }) @MaxLength(40, { each: true })
  skills!: string[];

  @IsString() @MaxLength(39) @Matches(/^(?:[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*)?$/)
  githubUsername!: string;
}
