import "./style.css";
import type { ReactNode } from "react";

export const metadata = {
  title: "Eventy · Invitation privée",
  robots: { index: false, follow: false },
};

export default function Layout({ children }: { children: ReactNode }) {
  return (
    <html lang="fr">
      <body>
        <main>{children}</main>
      </body>
    </html>
  );
}
