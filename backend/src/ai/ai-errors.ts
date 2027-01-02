import { HttpException } from '@nestjs/common';

const failures = {
  AI_DISABLED: [503, 'AI is disabled.'],
  AI_UNAVAILABLE: [503, 'AI is temporarily unavailable.'],
  AI_RETRIEVAL_UNAVAILABLE: [
    503,
    'Advisor sources are temporarily unavailable.',
  ],
  AI_PROVIDER_LIMITED: [503, 'AI provider capacity is temporarily limited.'],
  AI_TIMEOUT: [504, 'AI request timed out.'],
  AI_INVALID_RESPONSE: [502, 'AI returned an invalid or incomplete response.'],
  AI_RATE_LIMITED: [429, 'Too many AI requests. Please try again later.'],
  AI_DAILY_LIMIT_REACHED: [429, 'Daily AI request limit reached.'],
  AI_INVALID_REQUEST: [400, 'Invalid AI request.'],
} as const;

export class AiError extends HttpException {
  constructor(code: keyof typeof failures) {
    const [status, message] = failures[code];
    super({ code, message }, status);
  }
}
