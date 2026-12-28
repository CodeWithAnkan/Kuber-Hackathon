import { z } from "zod";

export const models = {
  coach: "call",
  documents: null,
  documentRead: null,
  analysis: "glm5.3-flash",
  assess: "sarvam-prism",
  dictate: "dictate-v1-2026-11-04",
  translate: "mayura:v1",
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
const identifier = z.string().regex(/^[A-Za-z0-9_-]{1,128}$/);
const configuration = z.object({
  COACH_ORG_ID: identifier.optional(),
  COACH_WORKSPACE_ID: identifier.optional(),
  COACH_APP_ID: identifier.optional(),
  COACH_VERSION: count.pipe(z.int().positive()).optional(),
  COACH_API_KEY: z
    .string()
    .regex(/^[!-~]+$/)
    .optional(),
  DAILY_COACH_LIMIT: count.default(0),
  SARVAM_API_KEY: z.string().regex(/^[!-~]+$/),
  DAILY_DEVICE_LIMIT: count.default(100),
  DAILY_GLOBAL_LIMIT: count,
  UPSTASH_REDIS_REST_URL: z
    .string()
    .regex(/^https:\/\/[a-z0-9-]+\.upstash\.io\/?$/)
    .optional(),
  UPSTASH_REDIS_REST_TOKEN: z
    .string()
    .regex(/^[!-~]+$/)
    .optional(),
  PORT: count.pipe(z.int().min(1).max(65535)).default(8080),
  DAILY_TRANSLATE_LIMIT: count.default(100),
  DAILY_CHAT_LIMIT: count,
  DAILY_STT_LIMIT: count,
  DAILY_TTS_LIMIT: count,
  DAILY_DOCUMENT_LIMIT: count.default(0),
  DAILY_DOCUMENT_READ_LIMIT: count.default(0),
  DAILY_ANALYSIS_LIMIT: count.default(0),
  ANALYSIS_MODEL: z.enum(["glm5.3-flash", "glm5.3"]).default("glm5.3-flash"),
  DAILY_PRISM_LIMIT: count.default(50),
  DAILY_DICTATE_LIMIT: count.default(20),
});
export function readConfig(env: NodeJS.ProcessEnv = process.env) {
  const result = configuration.safeParse(env);
  if (!result.success)
    throw new Error("Invalid or missing proxy environment settings");
  const data = result.data;
  const {
    COACH_ORG_ID: org_id,
    COACH_WORKSPACE_ID: workspace_id,
    COACH_APP_ID: app_id,
    COACH_VERSION: version,
    COACH_API_KEY: key,
  } = data;
  const coach =
    org_id && workspace_id && app_id && version && key
      ? { config: { org_id, workspace_id, app_id, version }, key }
      : undefined;
  if (
    !coach &&
    (org_id ||
      workspace_id ||
      app_id ||
      version ||
      key ||
      data.DAILY_COACH_LIMIT)
  )
    throw new Error("Incomplete coach configuration");
  const url = data.UPSTASH_REDIS_REST_URL;
  const token = data.UPSTASH_REDIS_REST_TOKEN;
  if (
    Boolean(url) !== Boolean(token) ||
    ((env.RENDER === "true" || env.NODE_ENV === "production") && !url)
  ) {
    throw new Error("Invalid or missing proxy environment settings");
  }
  return {
    port: data.PORT,
    coach,
    apiKey: data.SARVAM_API_KEY,
    deviceLimit: data.DAILY_DEVICE_LIMIT,
    globalLimit: data.DAILY_GLOBAL_LIMIT,
    quota: url && token ? { url: new URL(url).origin, token } : undefined,
    analysisModel: data.ANALYSIS_MODEL,
    daily: {
      coach: data.DAILY_COACH_LIMIT,
      documents: data.DAILY_DOCUMENT_LIMIT,
      documentRead: data.DAILY_DOCUMENT_READ_LIMIT,
      analysis: data.DAILY_ANALYSIS_LIMIT,
      assess: data.DAILY_PRISM_LIMIT,
      dictate: data.DAILY_DICTATE_LIMIT,
      translate: data.DAILY_TRANSLATE_LIMIT,
      chat: data.DAILY_CHAT_LIMIT,
      transcribe: data.DAILY_STT_LIMIT,
      speak: data.DAILY_TTS_LIMIT,
    },
  };
}
export type Config = ReturnType<typeof readConfig>;
