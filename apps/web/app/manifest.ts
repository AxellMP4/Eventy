import type { MetadataRoute } from "next";
export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "Eventy · Invitations",
    short_name: "Eventy",
    description: "Mes invitations et mes souvenirs",
    lang: "fr",
    id: "/",
    start_url: "/",
    scope: "/",
    display: "standalone",
    theme_color: "#141121",
    background_color: "#100e1a",
    icons: [
      { src: "/apple-icon.png", type: "image/png", sizes: "180x180" },
      { src: "/eagle.svg", type: "image/svg+xml", sizes: "any" },
    ],
  };
}
