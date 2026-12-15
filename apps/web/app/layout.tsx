import "./style.css";
import { Language } from "./Locale";
import type { ReactNode } from "react";

export const metadata = {
  title: "Eventy · Invitation privée",
  robots: { index: false, follow: false },
};

export default function Layout({ children }: { children: ReactNode }) {
  return (
    <html lang="fr">
      <body>
        <Language>
          <main>{children}</main>
        </Language>
      </body>
    </html>
  );
}
