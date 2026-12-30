export const AI_PROVIDER = Symbol('AI_PROVIDER');

export interface AiProvider {
  generate(prompt: string): Promise<string>;
}
