import {
  ArrayMaxSize,
  ArrayMinSize,
  ArrayUnique,
  IsArray,
  IsIn,
  IsInt,
  IsNumber,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateIf,
  validateSync,
} from 'class-validator';
import { AiError } from '../ai-errors.js';

export const levels = ['BEGINNER', 'INTERMEDIATE', 'ADVANCED'] as const;
export type Level = (typeof levels)[number];

export class ProjectPreferences {
  @IsString()
  @MaxLength(100)
  @Matches(/\p{L}/u)
  major!: string;

  @IsIn(levels)
  experienceLevel!: Level;

  @ValidateIf((_, value) => value !== undefined)
  @IsArray()
  @ArrayMaxSize(10)
  @ArrayUnique()
  @IsString({ each: true })
  @MaxLength(60, { each: true })
  @Matches(/\p{L}/u, { each: true })
  skills?: string[];

  @ValidateIf((_, value) => value !== undefined)
  @IsNumber()
  @Min(0)
  @Max(100_000)
  budgetNis?: number;

  @IsInt()
  @Min(1)
  @Max(52)
  durationWeeks!: number;

  @IsInt()
  @Min(1)
  @Max(10)
  teamSize!: number;

  @ValidateIf((_, value) => value !== undefined)
  @IsString()
  @MaxLength(500)
  @Matches(/\S/)
  constraints?: string;

  @IsIn(['en', 'ar'])
  language!: 'en' | 'ar';
}

export class AdvisorRequestDto extends ProjectPreferences {
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(6)
  @ArrayUnique()
  @IsString({ each: true })
  @MaxLength(60, { each: true })
  @Matches(/\p{L}/u, { each: true })
  interests!: string[];
}

export function parseAdvisorRequest(body: unknown): AdvisorRequestDto {
  return validatePreferences(new AdvisorRequestDto(), body);
}

// Check raw keys before transformation can silently discard reserved properties.
export function validatePreferences<T extends ProjectPreferences>(
  dto: T,
  body: unknown,
): T {
  if (
    !body ||
    typeof body !== 'object' ||
    Array.isArray(body) ||
    Object.keys(body).some((key) => !Object.hasOwn(dto, key))
  ) {
    throw new AiError('AI_INVALID_REQUEST');
  }
  Object.assign(dto, body);
  if (
    validateSync(dto, { whitelist: true, forbidNonWhitelisted: true }).length ||
    (dto.budgetNis !== undefined &&
      Number(dto.budgetNis.toFixed(2)) !== dto.budgetNis)
  ) {
    throw new AiError('AI_INVALID_REQUEST');
  }
  return dto;
}
