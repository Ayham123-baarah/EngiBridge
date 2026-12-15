import { IsString, MaxLength, MinLength, Matches } from 'class-validator';

export class LoginDto {
  // Keep the existing wire key for older clients; accept email or a public handle.
  @IsString()
  @MaxLength(254)
  @Matches(/^(?:[^@\s]+@[^@\s]+\.[^@\s]+|@?[A-Za-z0-9][A-Za-z0-9._]{2,39})$/)
  email!: string;

  @IsString()
  @MinLength(1)
  @MaxLength(1024)
  password!: string;
}
