
import { IsEmail, IsNotEmpty, IsString, MinLength, MaxLength, Matches, ValidateIf } from 'class-validator';

export class RegisterDto {
  @IsString()
  @IsNotEmpty()
  @MinLength(2)
  @MaxLength(80)
  name!: string;

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @Matches(/^[A-Za-z0-9][A-Za-z0-9._]{2,39}$/)
  username?: string;

  @IsEmail()
  @MaxLength(254)
  email!: string;

  @IsString()
  @MinLength(8)
  @MaxLength(128)
  @Matches(/^(?=.*[A-Za-z])(?=.*[0-9]).+$/, { message: 'Password must include a letter and a number' })
  password!: string;
}
