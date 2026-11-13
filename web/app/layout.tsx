import { ReticleDev } from './reticle-dev';
import type { Metadata } from "next";
import { Theme } from "@astryxdesign/core/theme";
import { themes, defaultThemeSlug } from "../astryx-themes";
import { messages } from "../messages/en";
import "./globals.css";

export const metadata: Metadata = {
  title: messages.appName,
  description: messages.appDescription,
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="en">
      <body>{process.env.NODE_ENV === 'development' ? <ReticleDev /> : null}
        {/* mode defaults to "system", so light and dark follow the device setting. */}
        <Theme theme={themes[defaultThemeSlug]}>{children}</Theme>
      </body>
    </html>
  );
}
