import { LanguageChoice } from "./Locale";
import { Scene, Trailer } from "./Eclipse";
import { Welcome } from "./Echo";
import Opening from "./Opening";
import { Concierge } from "./Signature";
import { Visit } from "./Pulse";
import { Atmosphere, Dock, type Look } from "./Atmosphere";
import Practical from "./Practical";
import Form from "./Form";
import type { CSSProperties } from "react";
import catalog from "./billet/TicketThemes.json";
import { Countdown, Program } from "./GuestExperience";
import "./guest.css";

export type EventDetails = {
  look?: Look;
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
    : scene >= 0 && scene < 300
      ? "/landscapes/" + scene + ".svg"
      : "/nuit.svg";
  const theme = catalog.styles[event.ticket_style ?? 0] ?? catalog.styles[0];
  const ink = catalog.inks[(event.ticket_tint ?? 0) - 1];
  const light = theme.layout === "paper" || theme.layout === "rail";
  const look = event.look;
  const accent =
    look?.accent && /^[0-9a-f]{6}$/i.test(look.accent)
      ? "#" + look.accent
      : "#" + (ink?.light ?? (light ? theme.base : theme.accent));
  return (
    <article
      className="invitation"
      data-design={theme.layout}
      data-world={look?.theme}
      data-font={look?.typeface}
      style={
        {
          "--brand": accent,
          "--pill":
            look?.button === "Carré"
              ? "5px"
              : look?.button === "Doux"
                ? "16px"
                : "50px",
          "--curve": (event.ticket_radius ?? 25) + "px",
        } as CSSProperties
      }
    >
      <div className="cover" data-motion={event.motion ?? 0}>
        {event.invitation_fx !== false && (
          <Opening
            name={look?.signature || event.name}
            sticker={look?.sticker || "🦅"}
            effect={look?.pulse?.opening}
          />
        )}
        <Atmosphere
          image={image}
          look={look}
          photo={!!event.cover}
          hue={event.hue ?? 0}
        />
        {(event.art ?? -1) >= 150 && !event.cover && !!event.motion && (
          <div
            aria-hidden
            className="e-dust"
            data-pattern={Math.floor(((event.art ?? 150) - 150) / 6) % 3}
          >
            {Array.from({ length: 18 }, (_, i) => (
              <i
                key={i}
                style={{
                  left: ((i * 38.2) % 100) + "%",
                  animationDelay: -i * 0.61 + "s",
                  animationDuration: 9 + (i % 5) + "s",
                }}
              />
            ))}
          </div>
        )}
        <Scene
          start={event.starts_at.toISOString()}
          end={event.ends_at?.toISOString()}
        />
      </div>
      <div className="content">
        <LanguageChoice />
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
        <Trailer src={look?.pulse?.video} />
        <Countdown
          start={event.starts_at.toISOString()}
          end={event.ends_at?.toISOString()}
        />
        <Welcome echo={look?.echo} />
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
        {look?.location && (
          <img
            className="location"
            alt="Aperçu du lieu"
            src={"data:image/jpeg;base64," + look.location}
          />
        )}
        <Concierge
          entries={[
            ["Où · Adresse · Lieu", event.venue],
            [
              "Quand · Horaires · Date",
              display(event.starts_at) +
                (event.ends_at ? " – " + display(event.ends_at) : ""),
            ],
            ["Tenue · Dress code", look?.pulse?.dress],
            ["Programme", event.program],
            ["Infos pratiques", event.practical],
            ["Plan · Accès", look?.pulse?.zones],
          ]}
        />
        <Visit
          look={look}
          start={event.starts_at.toISOString()}
          venue={event.venue}
          pin={event.map_pin}
        />
        <Program
          text={event.program}
          pin={event.map_pin}
          start={event.starts_at.toISOString()}
        />
        <Dock
          music={look?.music}
          program={event.program}
          open={event.is_open}
          pin={event.venue}
        />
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
            <div id="reponse">
              <Form
                slug={slug}
                name={event.name}
                question={event.question}
                fields={
                  event.question && Array.isArray(look?.echo?.questions)
                    ? look.echo.questions
                    : []
                }
                askEmail={event.ask_email}
                maxExtra={event.max_extra}
                rsvp={event.rsvp}
              />
            </div>
          </>
        ) : (
          <p>Les demandes sont fermées.</p>
        )}
      </div>
    </article>
  );
}
