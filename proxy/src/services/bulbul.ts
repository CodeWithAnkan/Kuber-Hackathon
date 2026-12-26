import { GatewayError } from "../errors.js";
import type { Upstream } from "../sarvam.js";
import type { Language } from "../schemas.js";

const speakers = {
  "ta-IN": "nila_ta_customer",
  "te-IN": "kavitha_te_conversation",
  "mr-IN": "ishita_mr_conversational",
  "gu-IN": "pooja_gu_conversational",
  "kn-IN": "chaitra_kn_conversation",
  "ml-IN": "anagha_ml_companion",
  "pa-IN": "anand_pa_conversation",
  "od-IN": "rashmita_or_companion",
  "en-IN": "shubh_enhi_banking",
  "hi-IN": "aparna_hi_customer",
  "bn-IN": "roopa_bn_conversational",
} satisfies Record<Language, string>;

const maxAudio = 6 * 1024 * 1024;
function invalid(): never {
  throw new GatewayError("UPSTREAM_BAD_RESPONSE");
}

// Only return bounded mono, PCM16 WAV. Walk chunks because valid encoders
// may include extra metadata between the format and audio chunks.
export function decodeSpeech(reply: unknown): Buffer {
  if (
    !reply ||
    typeof reply !== "object" ||
    !("audios" in reply) ||
    !Array.isArray(reply.audios) ||
    reply.audios.length !== 1
  )
    invalid();
  const encoded: unknown = reply.audios[0];
  if (
    typeof encoded !== "string" ||
    encoded.length < 60 ||
    encoded.length > (maxAudio / 3) * 4 ||
    encoded.length % 4 !== 0 ||
    /[^A-Za-z0-9+/=]/.test(encoded)
  )
    invalid();
  const wav = Buffer.from(encoded, "base64");
  if (
    wav.length < 46 ||
    wav.length > maxAudio ||
    wav.toString("base64") !== encoded ||
    wav.toString("latin1", 0, 4) !== "RIFF" ||
    wav.readUInt32LE(4) !== wav.length - 8 ||
    wav.toString("latin1", 8, 12) !== "WAVE"
  )
    invalid();
  let format = false;
  let audio = false;
  for (let pos = 12; pos < wav.length;) {
    if (wav.length - pos < 8) invalid();
    const tag = wav.toString("latin1", pos, pos + 4);
    const size = wav.readUInt32LE(pos + 4);
    const start = pos + 8;
    pos = start + size + (size % 2);
    if (pos > wav.length) invalid();
    if (tag === "fmt ") {
      if (
        format ||
        size < 16 ||
        wav.readUInt16LE(start) !== 1 ||
        wav.readUInt16LE(start + 2) !== 1 ||
        wav.readUInt32LE(start + 4) !== 16000 ||
        wav.readUInt32LE(start + 8) !== 32000 ||
        wav.readUInt16LE(start + 12) !== 2 ||
        wav.readUInt16LE(start + 14) !== 16
      )
        invalid();
      format = true;
    } else if (tag === "data") {
      if (!format || audio || size === 0 || size % 2 !== 0) invalid();
      audio = true;
    }
  }
  if (!audio) invalid();
  return wav;
}

export async function synthesize(
  send: Upstream,
  text: string,
  language: Language,
) {
  const result = await send({
    text,
    language_code: language,
    speaker: speakers[language],
    output_audio_codec: "wav",
    speech_sample_rate: 16000,
    pace: 1,
  });
  return decodeSpeech(result);
}
