
import { IsString, MinLength, Matches } from 'class-validator';

export class LoginDto {
  @IsString()
  @Matches(/^(?:[^@\s]+@[^@\s]+\.[^@\s]+|@?[A-Za-z0-9][A-Za-z0-9._]{2,39})$/)
  email!: string;

  @IsString()
  @MinLength(1)
  password!: string;
}
