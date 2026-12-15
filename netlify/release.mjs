// Netlify ignore returns 0 to skip. Only deliberate releases on main spend production credits.
import { execFileSync } from "node:child_process";
const git = (...args) => execFileSync("git", args, { encoding:"utf8" }).trim();
if (process.env.CONTEXT !== "production") process.exit(1);
const skip = reason => {console.log("Eventy · " + reason); process.exit(0)};
try {
 const tag = "[eventy-web]";
 if(!git("log","-1","--format=%s").includes(tag))skip("publication groupée en attente");
 const local = new Intl.DateTimeFormat("en-CA",{timeZone:"America/Los_Angeles",year:"numeric",month:"2-digit",day:"2-digit"});
 function cycle(date) {
    const parts=Object.fromEntries(local.formatToParts(date).map(x=>[x.type,Number(x.value)]));
    return parts.year*12+parts.month-(parts.day<19?1:0);
 }
 const current=cycle(new Date());
 const history=git("log","--first-parent","--format=%ct%x09%s").split("\n");
 let count=0, full=false;
 for (const row of history) {
    const [ts,...subject]=row.split("\t");
    if (cycle(new Date(Number(ts)*1000))<current) {full=true;break}
    if (subject.join(" ").includes(tag)) count++;
 }
 if(!full && git("rev-parse","--is-shallow-repository")==="true")skip("historique incomplet, publication suspendue");
 if(count>8)skip("huit versions déjà réservées pour ce cycle");
 console.log("Eventy · publication "+count+"/8");
} catch {skip("historique indisponible")}
process.exit(1);
