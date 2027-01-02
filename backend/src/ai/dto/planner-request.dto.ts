import { IsString, Matches, MaxLength } from 'class-validator';
import {
  ProjectPreferences,
  validatePreferences,
} from './advisor-request.dto.js';

export class PlannerRequestDto extends ProjectPreferences {
  @IsString()
  @MaxLength(120)
  @Matches(/\p{L}/u)
  title!: string;

  @IsString()
  @MaxLength(1200)
  @Matches(/\p{L}/u)
  description!: string;
}

export function parsePlannerRequest(body: unknown) {
  return validatePreferences(new PlannerRequestDto(), body);
}
