import { IsString, Matches, MinLength } from 'class-validator';

export class ChangePasswordDto {
  @IsString() @MinLength(1)
  currentPassword!: string;

  @IsString() @MinLength(8)
  @Matches(/^(?=.*[A-Za-z])(?=.*[0-9]).+$/, {
    message: 'New password must include a letter and number',
  })
  newPassword!: string;
}
