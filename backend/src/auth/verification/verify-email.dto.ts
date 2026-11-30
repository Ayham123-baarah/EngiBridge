import { IsString, IsUUID, Matches } from 'class-validator';

export class VerifyEmailDto {
  @IsUUID('4')
  verificationId!: string;

  @IsString()
  @Matches(/^\d{6}$/, { message: 'Verification code must contain six digits' })
  code!: string;
}
