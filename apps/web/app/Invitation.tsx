import Form from "./Form";

export type EventDetails = {
  name: string;
  venue: string;
  starts_at: Date;
  is_open: boolean;
};

export default function Invitation({
  event,
  slug,
}: {
  event: EventDetails;
  slug?: string;
}) {
  const date = event.starts_at.toLocaleDateString("fr-FR", {
    weekday: "long",
    day: "numeric",
    month: "long",
    year: "numeric",
    timeZone: "Europe/Paris",
  });
  const time = event.starts_at.toLocaleTimeString("fr-FR", {
    hour: "2-digit",
    minute: "2-digit",
    timeZone: "Europe/Paris",
  });
  return (
    <article>
      <div className="cover" aria-hidden="true" />
      <div className="content">
        <header>
          <span aria-hidden>✦</span> Invitation privée
        </header>
        <h1>{event.name}</h1>
        <dl>
          <div>
            <dt>Quand</dt>
            <dd>
              <time dateTime={event.starts_at.toISOString()}>
                {date} à {time.replace(":", " h ")}
              </time>
            </dd>
          </div>
          <div>
            <dt>Où</dt>
            <dd>{event.venue}</dd>
          </div>
        </dl>
        {event.is_open ? (
          <Form slug={slug} />
        ) : (
          <p>Les demandes sont fermées.</p>
        )}
      </div>
    </article>
  );
}
