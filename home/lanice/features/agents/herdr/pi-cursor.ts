import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export default function (pi: ExtensionAPI) {
  if (!process.env.HC_TERMINAL_ID) return;

  // Herdr resumes Pi outside fish's wrappers and resets the shape on reopen.
  function barCursor() {
    process.stdout.write("\x1b[6 q");
  }

  pi.on("session_start", (_event, ctx) => {
    if (ctx.mode !== "tui") return;
    barCursor();
    process.on("SIGWINCH", barCursor);
  });

  pi.on("session_shutdown", () => {
    process.off("SIGWINCH", barCursor);
  });
}
