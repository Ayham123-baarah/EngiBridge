import { IsString, Length } from 'class-validator';

export class RecipientSearchDto {
  @IsString()
  @Length(2, 80)
  q!: string;
}
