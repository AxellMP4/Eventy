import Practical from "./Practical";
import Form from "./Form";
import type { CSSProperties } from "react";
import catalog from "./billet/TicketThemes.json";
import { Countdown, Program } from "./GuestExperience";
import "./guest.css";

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
  art?: number;
  hue?: number;
  motion?: number;
  question?: string;
  ask_email?: boolean;
  rsvp?: boolean;
  max_extra?: number;
  map_pin?: string;
  program?: string;
  invitation_fx?: boolean;
  ticket_style?: number;
  ticket_tint?: number;
  ticket_radius?: number;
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
  const scene = event.art ?? -1;
  const image = event.cover
    ? "data:image/jpeg;base64," + event.cover
    : scene >= 0 && scene < 72
      ? "/landscapes/" + scene + ".svg"
      : "/nuit.svg";
  const theme = catalog.styles[event.ticket_style ?? 0] ?? catalog.styles[0];
  const ink = catalog.inks[(event.ticket_tint ?? 0) - 1];
  const light = theme.layout === "paper" || theme.layout === "rail";
  const accent = "#" + (ink?.light ?? (light ? theme.base : theme.accent));
  return (
    <article
      className="invitation"
      data-design={theme.layout}
      style={
        {
          "--brand": accent,
          "--curve": (event.ticket_radius ?? 25) + "px",
        } as CSSProperties
      }
    >
      <div className="cover" data-motion={event.motion ?? 0} aria-hidden="true">
        {event.invitation_fx !== false && (
          <div className="envelope">
            <div>🦅</div>
          </div>
        )}
        <img
          src={image}
          alt=""
          style={{
            filter: "hue-rotate(" + (event.hue ?? 0) + "deg)",
            objectPosition: event.cover ? "center" : "76% 50%",
          }}
        />
      </div>
      <div className="content">
        <header>
          <svg aria-hidden="true" width="22" height="22" viewBox="0 0 24 24">
            <path
              fill="currentColor"
              d="M12 0C13.5 9 15 10.5 24 12C15 13.5 13.5 15 12 24C10.5 15 9 13.5 0 12C9 10.5 10.5 9 12 0Z"
            />
          </svg>{" "}
          Invitation privée
        </header>
        <h1>{event.name}</h1>
        <Countdown
          start={event.starts_at.toISOString()}
          end={event.ends_at?.toISOString()}
        />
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
        <Program text={event.program} pin={event.map_pin} />
        {slug && (
          <Practical
            pin={event.map_pin}
            title={event.name}
            venue={event.venue}
            start={event.starts_at.toISOString()}
            end={event.ends_at?.toISOString()}
          />
        )}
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
