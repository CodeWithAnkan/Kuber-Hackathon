import type { Request, RequestHandler } from "express";
import multer from "multer";
import { GatewayError } from "./errors.js";

const maxBytes = 2 * 1024 * 1024;
const multipart = multer({
  storage: multer.memoryStorage(),
  limits: {
    files: 1,
    fields: 2,
    parts: 4,
    fieldSize: 32,
    fieldNameSize: 32,
    fileSize: maxBytes,
  },
}).single("file");
export const upload: RequestHandler = (req, res, next) => {
  if (!req.is("multipart/form-data")) throw new GatewayError("VALIDATION");
  if (Number(req.headers["content-length"]) > maxBytes) {
    req.once("end", () => next(new GatewayError("TOO_LARGE")));
    req.resume();
    return;
  }
  let received = 0;
  req.on("data", (chunk: Buffer) => {
    received += chunk.length;
  });
  multipart(req, res, (err) => {
    if (received > maxBytes || err?.code === "LIMIT_FILE_SIZE")
      return next(new GatewayError("TOO_LARGE"));
    next(err ? new GatewayError("VALIDATION") : undefined);
  });
};

export function audioForm(req: Request) {
  if (req.file?.mimetype !== "audio/wav") throw new GatewayError("VALIDATION");
  const body = new FormData();
  body.set("file", pcm(req.file.buffer), "clip.wav");
  return body;
}

// Walk RIFF chunks so recorder metadata cannot change the measured audio duration.
function pcm(bytes: Buffer) {
  const invalid = () => {
    throw new GatewayError("VALIDATION");
  };
  const tag = (at: number) => bytes.toString("latin1", at, at + 4);
  if (
    bytes.length < 44 ||
    tag(0) !== "RIFF" ||
    tag(8) !== "WAVE" ||
    bytes.readUInt32LE(4) !== bytes.length - 8
  )
    invalid();
  let format = false;
  let audio: Buffer | undefined;
  for (let at = 12; at < bytes.length;) {
    if (at + 8 > bytes.length) invalid();
    const size = bytes.readUInt32LE(at + 4);
    const start = at + 8;
    const end = start + size;
    if (end + (size % 2) > bytes.length) invalid();
    if (tag(at) === "fmt ") {
      if (
        format ||
        size < 16 ||
        bytes.readUInt16LE(start) !== 1 ||
        bytes.readUInt16LE(start + 2) !== 1 ||
        bytes.readUInt32LE(start + 4) !== 16000 ||
        bytes.readUInt32LE(start + 8) !== 32000 ||
        bytes.readUInt16LE(start + 12) !== 2 ||
        bytes.readUInt16LE(start + 14) !== 16
      )
        invalid();
      format = true;
    } else if (tag(at) === "data") {
      if (!format || audio || !size || size % 2) invalid();
      if (size > 25 * 32000) throw new GatewayError("TOO_LARGE");
      audio = bytes.subarray(start, end);
    }
    at = end + (size % 2);
  }
  if (!audio) return invalid();
  // Rebuild a minimal header and omit any embedded metadata before upload.
  const header = Buffer.alloc(44);
  header.write("RIFF");
  header.writeUInt32LE(audio.length + 36, 4);
  header.write("WAVEfmt ", 8);
  header.writeUInt32LE(16, 16);
  header.writeUInt16LE(1, 20);
  header.writeUInt16LE(1, 22);
  header.writeUInt32LE(16000, 24);
  header.writeUInt32LE(32000, 28);
  header.writeUInt16LE(2, 32);
  header.writeUInt16LE(16, 34);
  header.write("data", 36);
  header.writeUInt32LE(audio.length, 40);
  return new Blob([new Uint8Array(header), new Uint8Array(audio)], {
    type: "audio/wav",
  });
}
