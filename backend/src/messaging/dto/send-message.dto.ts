import { IsString, IsUUID, Matches, MaxLength } from 'class-validator';

export class SendMessageDto {
  @IsUUID()
  clientMessageId!: string;

  @IsString()
  @MaxLength(2000)
  @Matches(/\S/u, { message: 'Message must not be blank' })
  @Matches(/^[^\u0000]*$/u, { message: 'Message contains an invalid character' })
  body!: string;
}
