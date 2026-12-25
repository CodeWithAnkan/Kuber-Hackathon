import { z } from "zod";

export const models = {
  chat: "sarvam-105b",
  transcribe: "saaras:v4",
  speak: "bulbul:v4-flash",
} as const;
export type Operation = keyof typeof models;
const count = z
  .string()
  .regex(/^\d+$/)
  .transform(Number)
  .pipe(z.int().nonnegative());
const configuration = z.object({
  SARVAM_API_KEY: z.string().regex(/^[!-~]+$/),
  PUBLIC_DEMO_CODE: z.string().regex(/^KUBER-[A-Z0-9-]{4,24}$/),
  UPSTASH_REDIS_REST_URL: z
    .string()
    .regex(/^https:\/\/[a-z0-9-]+\.upstash\.io\/?$/)
    .optional(),
  UPSTASH_REDIS_REST_TOKEN: z
    .string()
    .regex(/^[!-~]+$/)
    .optional(),
  PORT: count.pipe(z.int().min(1).max(65535)).default(8080),
  DAILY_CHAT_LIMIT: count,
  DAILY_STT_LIMIT: count,
  DAILY_TTS_LIMIT: count,
});
export function readConfig(env: NodeJS.ProcessEnv = process.env) {
  const result = configuration.safeParse(env);
  if (!result.success)
    throw new Error("Invalid or missing proxy environment settings");
  const data = result.data;
  const url = data.UPSTASH_REDIS_REST_URL;
  const token = data.UPSTASH_REDIS_REST_TOKEN;
  if (
    data.PUBLIC_DEMO_CODE === data.SARVAM_API_KEY ||
    data.PUBLIC_DEMO_CODE === token ||
    Boolean(url) !== Boolean(token) ||
    ((env.RENDER === "true" || env.NODE_ENV === "production") && !url)
  ) {
    throw new Error("Invalid or missing proxy environment settings");
  }
  return {
    port: data.PORT,
    apiKey: data.SARVAM_API_KEY,
    publicCode: data.PUBLIC_DEMO_CODE,
    quota: url && token ? { url: new URL(url).origin, token } : undefined,
    daily: {
      chat: data.DAILY_CHAT_LIMIT,
      transcribe: data.DAILY_STT_LIMIT,
      speak: data.DAILY_TTS_LIMIT,
    },
  };
}
export type Config = ReturnType<typeof readConfig>;
