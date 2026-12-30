export const AI_PROVIDER = Symbol('AI_PROVIDER');

export interface StructuredResponse {
  readonly jsonSchema: Readonly<Record<string, unknown>>;
}

export interface AiProvider {
  generate(prompt: string, response?: StructuredResponse): Promise<string>;
}
