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
    const response = Response.json({url, reference_id});
    url = null;
    return response;
  };
  window.onunhandledrejection = event => {
    event.preventDefault();
    send(event.reason?.name === "NotAllowedError" ? "permission" : "error");
  };
  try {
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
      stateCallback: state => { if (state === "connected") send("active"); },
      endCallback: () => send("ended"),
      transcriptCallback: ({role, content}) => {
        if (["user", "bot"].includes(role) && typeof content === "string")
          send(role, content.slice(0,1200));
      }
    });
    window.stopCoach = () => {
      closed = true;
      return agent.stop();
    };
    await agent.start();
    await agent.waitForDisconnect();
    send("error");
  } catch (error) {
    send(error.name === "NotAllowedError" ? "permission" : "error");
  }
}
