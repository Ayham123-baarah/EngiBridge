import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, Max, Min } from 'class-validator';

export class ChatReportsQuery {
  @IsOptional() @IsIn(['pending','resolved']) status?: 'pending'|'resolved';
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(10000) page?: number;
}
