import Form from "./Form";

export type EventDetails = {
  name: string;
  venue: string;
  starts_at: Date;
  is_open: boolean;
  ends_at?: Date;
  closes_at?: Date;
  intro?: string;
  practical?: string;
  cover?: string;
  question?: string;
  ask_email?: boolean;
  rsvp?: boolean;
  max_extra?: number;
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
  const display = (d: Date) =>
    d.toLocaleString("fr-FR", {
      timeZone: "Europe/Paris",
      day: "numeric",
      month: "short",
      hour: "2-digit",
      minute: "2-digit",
    });
  return (
    <article>
      <div className="cover" aria-hidden="true">
        {event.cover && (
          <img src={"data:image/jpeg;base64," + event.cover} alt="" />
        )}
      </div>
      <div className="content">
        <header>
          <span aria-hidden>✦</span> Invitation privée
        </header>
        <h1>{event.name}</h1>
        {event.intro && <p className="intro">{event.intro}</p>}
        <dl>
          <div>
            <dt>Quand</dt>
            <dd>
              <time dateTime={event.starts_at.toISOString()}>
                {date} à {time.replace(":", " h ")}
              </time>
              {event.ends_at && (
                <small>Fin le {display(event.ends_at)} · heure de Paris</small>
              )}
            </dd>
          </div>
          <div>
            <dt>Où</dt>
            <dd>{event.venue}</dd>
          </div>
          {event.practical && (
            <div>
              <dt>À savoir</dt>
              <dd className="details">{event.practical}</dd>
            </div>
          )}
        </dl>
        {event.is_open ? (
          <>
            {event.closes_at && (
              <p className="note deadline">
                Réponse avant le {display(event.closes_at)}
              </p>
            )}
            <Form
              slug={slug}
              name={event.name}
              question={event.question}
              askEmail={event.ask_email}
              maxExtra={event.max_extra}
              rsvp={event.rsvp}
            />
          </>
        ) : (
          <p>Les demandes sont fermées.</p>
        )}
      </div>
    </article>
  );
}
