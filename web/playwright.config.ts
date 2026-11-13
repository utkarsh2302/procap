import { defineConfig } from "@playwright/test";

// Port 3317 is ProCap's own, so tests never hit another local app's server.
const baseURL = "http://localhost:3317";

export default defineConfig({
  testDir: "./e2e",
  use: { baseURL },
  webServer: {
    command: "npm run build && npx next start -p 3317",
    url: baseURL,
    reuseExistingServer: false,
    timeout: 180_000,
  },
});
