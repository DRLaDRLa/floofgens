import { init } from "./redoc.standalone.js";

init("openapi.yaml", {
  disableTelemetry: true,
  navigation: { actions: { hide: true } }, // "Open in ChatGPT" and similar
}, document.getElementById("docs"));
