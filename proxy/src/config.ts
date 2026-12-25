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
  DEMO_ACCESS_CODE_HASHES: z
    .string()
    .transform((s) => s.split(",").map((v) => v.trim().toLowerCase()))
    .pipe(
      z
        .array(z.string().regex(/^[a-f0-9]{64}$/))
        .min(1)
        .max(10000),
    ),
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
  return {
    port: data.PORT,
    apiKey: data.SARVAM_API_KEY,
    codeHashes: data.DEMO_ACCESS_CODE_HASHES,
    daily: {
      chat: data.DAILY_CHAT_LIMIT,
      transcribe: data.DAILY_STT_LIMIT,
      speak: data.DAILY_TTS_LIMIT,
    },
  };
}
export type Config = ReturnType<typeof readConfig>;
