import { IsEmail, IsString, MinLength, MaxLength } from 'class-validator';

export class ChangeUnverifiedEmailDto {
  @IsEmail()
  @MaxLength(254)
  email!: string;

  @IsString()
  @MinLength(1)
  @MaxLength(4096)
  password!: string;
}
