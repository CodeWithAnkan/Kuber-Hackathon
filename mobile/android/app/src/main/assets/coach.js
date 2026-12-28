// Only this bundled page runs in the call WebView. Dart has already made
// the SDK's one bootstrap request through the authenticated Kuber transport.
async function startCoach({url, reference_id, language, ...settings}) {
  let closed = false;
  const send = (type, text = "") => {
    if (!closed) Kuber.event(type, text);
  };
  window.fetch = async (path, options) => {
    if (!url || options.method !== "GET" || !path.startsWith("/coach/orgs/"))
      throw Error("Unexpected request");
    const response = new Response(JSON.stringify({url, reference_id}), {headers: {"Content-Type": "application/json"}});
    url = null;
    return response;
  };
  const failure = error => send(
    error?.name === "NotAllowedError" ? "permission" :
    ["NotFoundError", "NotReadableError", "AbortError"].includes(error?.name) ? "microphone" : "error"
  );
  window.onunhandledrejection = event => {
    event.preventDefault();
    failure(event.reason);
  };
  try {
    let speaking = false, lastLevel = -Infinity;
    const agent = new Sarvam.ConversationAgent({
      apiKey: "",
      baseUrl: "/coach/",
      config: {
        ...settings, user_identifier_type: "custom",
        interaction_type: Sarvam.InteractionType.CALL,
        initial_language_name: language,
        input_sample_rate: 16000, output_sample_rate: 16000
      },
      audioInterface: new Sarvam.BrowserAudioInterface(),
      stateCallback: state => {
        speaking = state === "speaking";
        if (state === "connected") send("active");
        if (["listening", "speaking", "error"].includes(state)) send(state);
      },
      // Only a bounded display level crosses the bridge, never samples.
      audioLevelCallback: ({direction, rms}) => {
        if (closed || direction !== (speaking ? "output" : "input")) return;
        const now = performance.now();
        if (now - lastLevel < 80 || !Number.isFinite(rms)) return;
        lastLevel = now;
        send("level", String(Math.round(Math.min(1, Math.max(0, rms * 5)) * 100)));
      },
      endCallback: () => send("ended"),
      transcriptCallback: ({role, content}) => {
        if (["user", "bot"].includes(role) && typeof content === "string")
          send(role, content.slice(0,1200));
      }
    });
    window.setCoachMuted = muted => {
      if (closed) return null;
      if (muted) agent.mute();
      else agent.unmute();
      return agent.isMuted();
    };
    window.stopCoach = () => {
      closed = true;
      return agent.stop();
    };
    await agent.start();
    await agent.waitForDisconnect();
    send("error");
  } catch (error) {
    failure(error);
  }
}
