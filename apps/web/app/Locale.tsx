"use client";
import {
  createContext,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from "react";
const dictionary = {
  open: [
    "Glisser vers le haut ou toucher ↑",
    "Swipe up or tap ↑",
    "Desliza hacia arriba o toca ↑",
    "Scorri verso l’alto o tocca ↑",
    "Nach oben wischen oder tippen ↑",
  ],
  respond: [
    "Répondre à l’invitation",
    "Respond to invitation",
    "Responder a la invitación",
    "Rispondi all’invito",
    "Auf Einladung antworten",
  ],
  answer: [
    "Votre réponse",
    "Your reply",
    "Tu respuesta",
    "La tua risposta",
    "Deine Antwort",
  ],
  yes: [
    "Je souhaite participer",
    "I’ll attend",
    "Asistiré",
    "Parteciperò",
    "Ich bin dabei",
  ],
  no: [
    "Je ne pourrai pas venir",
    "I can’t make it",
    "No podré ir",
    "Non potrò venire",
    "Ich kann nicht kommen",
  ],
  first: ["Prénom", "First name", "Nombre", "Nome", "Vorname"],
  last: ["Nom", "Last name", "Apellidos", "Cognome", "Nachname"],
  phone: ["Téléphone", "Phone", "Teléfono", "Telefono", "Telefon"],
  email: [
    "Adresse e-mail (facultatif)",
    "Email (optional)",
    "Correo (opcional)",
    "Email (facoltativa)",
    "E-Mail (optional)",
  ],
  extra: [
    "Accompagnants",
    "Additional guests",
    "Acompañantes",
    "Accompagnatori",
    "Begleitpersonen",
  ],
  solo: ["Je viens seul(e)", "Just me", "Solo yo", "Solo io", "Nur ich"],
  group: [
    "Un billet pour le groupe. Demandez à l’organisateur de séparer les places si nécessaire.",
    "One group ticket. Ask the host for separate tickets if needed.",
    "Un billete de grupo. Pide billetes separados al organizador si hace falta.",
    "Un biglietto di gruppo. Chiedi all’organizzatore i biglietti separati.",
    "Eine Gruppenkarte. Bitte bei Bedarf um einzelne Tickets.",
  ],
  send: [
    "Envoyer ma demande",
    "Send request",
    "Enviar solicitud",
    "Invia richiesta",
    "Anfrage senden",
  ],
  decline: [
    "Signaler mon absence",
    "Decline",
    "No asistiré",
    "Rifiuta",
    "Absagen",
  ],
  back: ["Retour", "Back", "Volver", "Indietro", "Zurück"],
  track: [
    "Suivre ma demande",
    "Track request",
    "Ver mi solicitud",
    "Segui richiesta",
    "Anfrage verfolgen",
  ],
  thanks: [
    "Demande reçue",
    "Request received",
    "Solicitud recibida",
    "Richiesta ricevuta",
    "Anfrage erhalten",
  ],
  received: [
    "Réponse reçue",
    "Reply received",
    "Respuesta recibida",
    "Risposta ricevuta",
    "Antwort erhalten",
  ],
  absent: [
    "Absence enregistrée. Aucun billet délivré.",
    "Declined. No ticket issued.",
    "Ausencia registrada. Sin billete.",
    "Assenza registrata. Nessun biglietto.",
    "Absage gespeichert. Kein Ticket.",
  ],
  wait: [
    "L’organisateur doit valider la demande. Seul un billet personnel permet d’entrer.",
    "Waiting for host approval. A personal ticket is required for entry.",
    "Pendiente de aprobación. Se necesita un billete personal para entrar.",
    "In attesa di conferma. Per entrare serve un biglietto personale.",
    "Freigabe ausstehend. Ein persönliches Ticket ist für den Eintritt erforderlich.",
  ],
  calendar: [
    "Ajouter au calendrier",
    "Add to calendar",
    "Añadir al calendario",
    "Aggiungi al calendario",
    "Zum Kalender hinzufügen",
  ],
  route: ["Itinéraire", "Directions", "Cómo llegar", "Indicazioni", "Route"],
  privacy: [
    "Nom, prénom et téléphone obligatoires pour la réponse et le billet. L’organisateur prévoit la suppression 30 jours après l’événement. Contactez-le pour corriger ou supprimer vos données.",
    "Name and phone required for replies and tickets. The host plans deletion 30 days after the event. Contact them to edit or erase your data.",
    "Nombre y teléfono obligatorios para respuestas y entradas. El organizador prevé borrarlos 30 días después del evento. Contacta con él para corregirlos o eliminarlos.",
    "Nome e telefono obbligatori per risposte e biglietti. L’organizzatore prevede la cancellazione 30 giorni dopo l’evento. Contattalo per modificare o cancellare i dati.",
    "Name und Telefon sind für Antwort und Ticket erforderlich. Löschung 30 Tage nach dem Event geplant. Für Änderungen oder Löschung bitte den Gastgeber kontaktieren.",
  ],
};
const Locale = createContext({ index: 0, choose: (_i: number) => {} });
export function Language({ children }: { children: ReactNode }) {
  const [index, set] = useState(0);
  function choose(i: number) {
    set(i);
    try {
      localStorage.setItem("eventy-language", String(i));
    } catch {}
  }
  useEffect(() => {
    try {
      const i = Number(
        localStorage.getItem("eventy-language") ??
          ["fr", "en", "es", "it", "de"].indexOf(
            navigator.language.slice(0, 2),
          ),
      );
      if (Number.isInteger(i) && i >= 0 && i < 5) set(i);
    } catch {}
    if ("serviceWorker" in navigator)
      navigator.serviceWorker.register("/sw.js").catch(() => {});
  }, []);
  return (
    <Locale.Provider value={{ index, choose }}>{children}</Locale.Provider>
  );
}
export function useWords() {
  const { index } = useContext(Locale);
  return (k: keyof typeof dictionary) => dictionary[k][index];
}
export function LanguageChoice() {
  const { index, choose } = useContext(Locale);
  return (
    <select
      className="lang-pick"
      aria-label="Langue du formulaire"
      value={index}
      onChange={(e) => choose(Number(e.target.value))}
    >
      {["Français", "English", "Español", "Italiano", "Deutsch"].map(
        (lang, i) => (
          <option key={lang} value={i}>
            {lang}
          </option>
        ),
      )}
    </select>
  );
}
