import { Type } from 'class-transformer';
import { IsBoolean, IsEnum, IsIn, IsInt, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';
import { CommunityPostType, CommunityReactionType } from '../generated/prisma/client.js';

export class CommunityPostDto {
  @IsEnum(CommunityPostType) type!: CommunityPostType;
  @IsString() @MaxLength(4000) body!: string;
}
export class CommunityCommentDto {
  @IsString() @MaxLength(2000) body!: string;
}
export class CommunityReactionDto {
  @IsEnum(CommunityReactionType) type!: CommunityReactionType;
  @IsBoolean() active!: boolean;
}
export class CommunityFeedQuery {
  @IsOptional() @IsEnum(CommunityPostType) type?: CommunityPostType;
  @IsOptional() @IsIn(['all','mine','saved']) scope?: 'all' | 'mine' | 'saved';
  @IsOptional() @IsString() @MaxLength(100) q?: string;
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(10000) page?: number;
}
export class CommunityPageQuery {
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(10000) page?: number;
}
