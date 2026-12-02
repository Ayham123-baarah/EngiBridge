import { IsBoolean, IsIn, IsString, MaxLength } from 'class-validator';

export class SetBlockDto {
  @IsBoolean() blocked!: boolean;
}
export class ChatReportDto {
  @IsIn(['SPAM', 'HARASSMENT', 'FRAUD', 'OTHER']) reason!: string;
  @IsString()
  @MaxLength(500)
  detail!: string;
}
