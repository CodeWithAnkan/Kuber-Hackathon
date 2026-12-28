import { execFileSync } from "node:child_process";
import { randomBytes } from "node:crypto";
import { once } from "node:events";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { createServer } from "node:https";
import { fileURLToPath } from "node:url";

const directory = new URL("./build/phone-test/", import.meta.url);
const path = (filename) => fileURLToPath(new URL(filename, directory));
const host = "127.0.0.1";
const port = 8443;
const command = import.meta.main ? process.argv[2] : undefined;
const cert = path("gateway.pem");
const key = path("gateway.p12");
const passwordFile = path("gateway-password");

if (command === "prepare") {
  mkdirSync(directory, { recursive: true });
  if (![cert, key, passwordFile].some(existsSync)) {
    const passphrase = randomBytes(24).toString("base64url");
    const env = { ...process.env, KUBER_PHONE_TLS_PASSWORD: passphrase };
    const store = [
      "-keystore",
      key,
      "-storepass:env",
      "KUBER_PHONE_TLS_PASSWORD",
    ];
    execFileSync(
      "keytool",
      [
        "-genkeypair",
        "-alias",
        "gateway",
        "-keyalg",
        "RSA",
        "-keysize",
        "2048",
        "-storetype",
        "PKCS12",
        "-dname",
        "CN=Kuber Local Gateway",
        "-validity",
        "30",
        "-ext",
        "SAN=ip:" + host,
        "-ext",
        "EKU=serverAuth",
        ...store,
      ],
      { env, stdio: "inherit" },
    );
    execFileSync(
      "keytool",
      ["-exportcert", "-rfc", "-alias", "gateway", "-file", cert, ...store],
      { env, stdio: "inherit" },
    );
    writeFileSync(passwordFile, passphrase, { flag: "wx", mode: 0o600 });
  }
  if (![cert, key, passwordFile].every(existsSync)) {
    throw new Error("Incomplete TLS files in proxy/build/phone-test.");
  }
  console.log("Local HTTPS certificate ready in proxy/build/phone-test.");
} else if (command === "serve" || command === "live") {
  const [{ readConfig }, { createApp }] = await Promise.all([
    import("./dist/src/config.js"),
    import("./dist/src/server.js"),
  ]);
  const live = command === "live";
  const config = readConfig(phoneEnvironment(live, process.env));
  const app = createApp(config, {
    send: live
      ? fetch
      : async () => {
          throw new Error("Provider calls disabled");
        },
  });
  const server = createServer(
    {
      pfx: readFileSync(key),
      passphrase: readFileSync(passwordFile, "utf8"),
    },
    app,
  );
  server.requestTimeout = 30_000;
  server.headersTimeout = 10_000;
  server.listen(port, host);
  await once(server, "listening");
  console.log(`Kuber local gateway listening on https://${host}:${port}`);
  console.log(
    live
      ? `Live Sarvam enabled. Up to ${config.globalLimit} upstream attempts.`
      : "Provider calls disabled.",
  );
} else if (import.meta.main) {
  throw new Error("Usage: node proxy/phone-test.mjs prepare|serve|live");
}

export function phoneEnvironment(live, environment) {
  // Allow only phone-test settings. Never connect this runner to deployed Redis.
  const env = live ? environment : {};
  return {
    SARVAM_API_KEY: live ? env.SARVAM_API_KEY : "disabled",
    DAILY_DEVICE_LIMIT: env.DAILY_DEVICE_LIMIT ?? "24",
    DAILY_GLOBAL_LIMIT: live ? env.DAILY_GLOBAL_LIMIT ?? "24" : "0",
    DAILY_CHAT_LIMIT: env.DAILY_CHAT_LIMIT ?? "14",
    DAILY_STT_LIMIT: env.DAILY_STT_LIMIT ?? "3",
    DAILY_TTS_LIMIT: env.DAILY_TTS_LIMIT ?? "3",
    DAILY_TRANSLATE_LIMIT: env.DAILY_TRANSLATE_LIMIT ?? "3",
    DAILY_PRISM_LIMIT: env.DAILY_PRISM_LIMIT ?? "4",
    DAILY_DICTATE_LIMIT: env.DAILY_DICTATE_LIMIT ?? "4",
    COACH_API_KEY: env.COACH_API_KEY,
    COACH_ORG_ID: env.COACH_ORG_ID,
    COACH_WORKSPACE_ID: env.COACH_WORKSPACE_ID,
    COACH_APP_ID: env.COACH_APP_ID,
    COACH_VERSION: env.COACH_VERSION,
    DAILY_COACH_LIMIT: env.DAILY_COACH_LIMIT,
    DAILY_DOCUMENT_LIMIT: env.DAILY_DOCUMENT_LIMIT,
    DAILY_DOCUMENT_READ_LIMIT: env.DAILY_DOCUMENT_READ_LIMIT,
    DAILY_ANALYSIS_LIMIT: env.DAILY_ANALYSIS_LIMIT,
    ANALYSIS_MODEL: env.ANALYSIS_MODEL,
  };
}
