import { Equals, IsString, MaxLength, MinLength } from 'class-validator';

export class DeleteAccountDto {
  @IsString()
  @MinLength(1)
  @MaxLength(4096)
  currentPassword!: string;

  @Equals('DELETE')
  confirmation!: string;
}
