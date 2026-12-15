// La limite s’applique à l’entrée du réseau. Aucune adresse IP dans l’application.
export default async function invitations(_request, context) {
  const page = await context.next();
  page.headers.set("X-Robots-Tag", "noindex, nofollow, noarchive");
  return page;
}

export const config = {
  path: "/i/*",
  rateLimit: {
    windowLimit: 60,
    windowSize: 60,
    aggregateBy: ["ip", "domain"],
  },
};
