import { Type } from 'class-transformer';
import { IsBoolean, IsEnum, IsIn, IsInt, IsISO8601, IsOptional, IsString, IsUUID, Max, MaxLength, Min } from 'class-validator';
import { CommunityPostType, CommunityReactionType } from '../generated/prisma/client.js';

export class CommunityPostDto {
  @IsEnum(CommunityPostType) type!: CommunityPostType;
  @IsString() @MaxLength(4000) body!: string;
  @IsOptional() @IsIn(['PROJECT','COMPONENT','LISTING','NONE']) referenceKind?: string;
  @IsOptional() @IsString() @MaxLength(128) referenceId?: string;
}
export class CommunityCommentDto {
  @IsString() @MaxLength(2000) body!: string;
  @IsOptional() @IsUUID() parentId?: string;
}
export class CommunityReactionDto {
  @IsEnum(CommunityReactionType) type!: CommunityReactionType;
  @IsBoolean() active!: boolean;
}
export class CommunityFeedQuery {
  @IsOptional() @IsEnum(CommunityPostType) type?: CommunityPostType;
  @IsOptional() @IsIn(['all','mine','saved','liked','following','forYou']) scope?: 'all' | 'mine' | 'saved' | 'liked' | 'following' | 'forYou';
  @IsOptional() @IsUUID() authorId?: string;
  @IsOptional() @IsUUID() postId?: string;
  @IsOptional() @IsString() @MaxLength(100) q?: string;
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(10000) page?: number;
}
export class CommunityPageQuery {
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(10000) page?: number;
}

export class CommunityFollowDto {
  @IsBoolean() active!: boolean;
}
export class CommunityAnswerDto {
  @IsUUID() commentId!: string;
  @IsBoolean() active!: boolean;
}

export class CommunityReferenceQuery {
  @IsIn(['PROJECT','COMPONENT','LISTING']) kind!: string;
  @IsString() @MaxLength(100) q!: string;
}

export class CommunityReportDto {
  @IsIn(['SPAM','HARASSMENT','FRAUD','INTELLECTUAL_PROPERTY','OTHER']) reason!: string;
  @IsOptional() @IsString() @MaxLength(500) detail?: string;
}
export class CommunityResolveDto {
  @IsIn(['DISMISS','HIDE']) action!: 'DISMISS' | 'HIDE';
}

export class RestoreReportedListingDto {
  @IsString() @MaxLength(500) reason!: string;
  @IsInt() @Min(0) revision!: number;
}

export class CommunityActivityReadDto {
  @IsISO8601() through!: string;
}

export class ContentReportsQuery extends CommunityPageQuery {
  @IsOptional() @IsIn(['community','projects','marketplace']) scope?: 'community'|'projects'|'marketplace';
  @IsOptional() @IsIn(['pending','resolved']) status?: 'pending'|'resolved';
}
