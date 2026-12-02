import { IsString, Length } from 'class-validator';

export class RecipientSearchDto {
  @IsString()
  @Length(1, 80)
  q!: string;
}
