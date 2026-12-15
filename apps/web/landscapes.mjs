// Dessins panoramiques Eventy. Génération déterministe au build, rien à charger depuis un tiers.
import { mkdir, writeFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";
const root = fileURLToPath(new URL(".", import.meta.url));
const names = [
  "Clair de lune",
  "Aube alpine",
  "Forêt boréale",
  "Pics de jade",
  "Glacier rose",
  "Brume violette",
  "Cap du phare",
  "Voile d’or",
  "Atoll turquoise",
  "Archipel",
  "Pont suspendu",
  "Lagon corail",
  "Métropole",
  "Minuit néon",
  "Pagode",
  "Coupoles",
  "Citadelle",
  "Toits de Paris",
  "Saturne",
  "Éclipse",
  "Pluie d’étoiles",
  "Aurore polaire",
  "Les deux lunes",
  "Soleil rétro",
  "Sahara",
  "Canyon",
  "Volcan",
  "Oasis",
  "Savane",
  "Arizona",
  "Envol",
  "Cerisiers",
  "Prairie",
  "Moulins",
  "Voie lactée",
  "Lanternes",
];
const colors = [
  "05112e 214d9c a8cdff 102c65 040e28",
  "352449 e87d71 ffe4a9 875478 271f47",
  "032033 168f99 deffe3 11505b 041c33",
  "002d38 39ac96 fde6ac 106268 071c2b",
  "39296e e68aad fff4de 7168b5 292758",
  "221935 8665a5 ffc2be 503778 160e31",
  "0b2445 447aa5 ffd4a0 225174 071830",
  "492348 e26855 ffee9a 93455c 2b1740",
  "023559 13cacc fffabe 047e91 022c48",
  "151a50 586ac0 ffa6a0 30327b 0b1139",
  "33134c b03d83 ffcc95 673181 240f40",
  "263d72 e5828c ffe9bb 69519c 11254b",
  "0b2041 437ea7 ffc085 234e73 09182c",
  "190d39 5e1ab0 ff57a8 39116b 0c092a",
  "441433 df5068 ffd6a7 902745 260f2d",
  "2e2a56 9f7da4 ffe4b9 675079 282448",
  "232949 6876a1 f9d4c7 3b4574 0a1631",
  "15244c 5d6eac ffbda2 313977 0d1030",
  "190d40 584bb4 ffd8ff 292160 0d0b32",
  "080d28 592a5c ff8245 3c1b42 0b081e",
  "040f34 2453a4 c1dcff 182d62 060929",
  "03132f 067a89 91ffc7 095167 01162b",
  "241248 8f52a6 ffd1cf 512677 190d36",
  "2f0f59 b83c99 ffbc65 541568 130b35",
  "6e253b eb9060 fff6b0 b44b39 3c1a34",
  "471f42 be563f ffe3a2 9a3440 351832",
  "1d1838 a53547 ffaf59 5d283e 170f24",
  "052846 24a598 ffe1a2 1d6769 07273b",
  "621e40 ea7d45 ffe28a 833835 321127",
  "1e2954 d75155 ffd175 8c313f 241432",
  "144a78 75bce0 ffe6ac 386696 142e5a",
  "43275c d481af ffe2d2 784277 311940",
  "103f51 57afa0 f9efac 227275 092e40",
  "192358 8c69b0 ffbf92 554282 141d48",
  "020b29 293d8f 74bee5 12265e 030a24",
  "360f39 9d3550 ffab64 501734 190e2c",
];
function landscape(i) {
  const [top, mid, glow, far, ink] = colors[i].split(" ").map((x) => "#" + x);
  let seed = 47 + i * 113;
  const rand = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  const range = (n, fn) => Array.from({ length: n }, (_, k) => fn(k)).join("");
  const rect = (x, y, w, h, c, a = 1) =>
    '<rect x="' +
    x +
    '" y="' +
    y +
    '" width="' +
    w +
    '" height="' +
    h +
    '" fill="' +
    c +
    '" opacity="' +
    a +
    '"/>';
  const disc = (x, y, r, c, a = 1) =>
    '<circle cx="' +
    x +
    '" cy="' +
    y +
    '" r="' +
    r +
    '" fill="' +
    c +
    '" opacity="' +
    a +
    '"/>';
  const path = (d, c, a = 1) =>
    '<path d="' + d + '" fill="' + c + '" opacity="' + a + '"/>';
  const line = (d, c, w, a = 1) =>
    '<path d="' +
    d +
    '" fill="none" stroke="' +
    c +
    '" stroke-linecap="round" stroke-width="' +
    w +
    '" opacity="' +
    a +
    '"/>';
  const group = (x, y, s, code, rot = 0) =>
    '<g transform="translate(' +
    x +
    " " +
    y +
    ") scale(" +
    s +
    ") rotate(" +
    rot +
    ')">' +
    code +
    "</g>";
  const gradient = (id, stops, radial = false) => {
    const tag = radial ? "radialGradient" : "linearGradient";
    return (
      "<" +
      tag +
      ' id="' +
      id +
      '" ' +
      (radial ? "" : 'x2="0" y2="1"') +
      ">" +
      stops
        .map(
          ([c, o], n) =>
            '<stop offset="' +
            n / (stops.length - 1) +
            '" stop-color="' +
            c +
            '" stop-opacity="' +
            o +
            '"/>',
        )
        .join("") +
      "</" +
      tag +
      ">"
    );
  };
  const lit = i === 19 ? "#ff8b38" : i === 21 ? "#67ffbe" : glow;
  const x = [
    6, 8, 9, 10, 14, 15, 16, 17, 26, 27, 28, 29, 30, 31, 33, 35,
  ].includes(i)
    ? 632
    : 768;
  const y = [1, 7, 23, 24, 28, 29].includes(i) ? 202 : 145;
  const radius = [18, 19, 23, 24, 28].includes(i) ? 90 : 49 + (i % 4) * 6;
  const sea =
    (i < 24 && ![1, 3, 4, 5, 14, 16, 20, 21, 23].includes(i)) ||
    [27, 31, 33, 35].includes(i);
  const night = [
    0, 2, 9, 12, 13, 16, 17, 18, 19, 20, 21, 22, 23, 34, 35,
  ].includes(i);
  let out =
    '<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="420" viewBox="0 0 1000 420"><defs>' +
    gradient("sky", [
      [top, 1],
      [mid, 1],
      [glow, 1],
    ]) +
    gradient(
      "fog",
      [
        [lit, 0.94],
        [lit, 0.32],
        [lit, 0],
      ],
      true,
    ) +
    gradient("water", [
      [mid, 1],
      [far, 1],
      [ink, 1],
    ]) +
    gradient("light", [
      [glow, 1],
      ["#fff5dc", 1],
    ]) +
    gradient("earth", [
      [ink, 1],
      [top, 1],
    ]) +
    gradient("aurora", [
      [lit, 0],
      [lit, 0.6],
      [lit, 0],
    ]) +
    "</defs>" +
    rect(0, 0, 1000, 325, "url(#sky)") +
    rect(0, 325, 1000, 95, ink);
  if (night)
    out += range(125, () =>
      disc(
        rand() * 1000,
        rand() * 245,
        rand() * 1.4 + 0.3,
        "#fff",
        rand() * 0.78 + 0.12,
      ),
    );
  if (i === 21 || i === 34)
    out += range(7, (k) =>
      path(
        "M-100 " +
          (200 - k * 12) +
          " Q350 " +
          (-200 + k * 35) +
          " 620 " +
          (90 - k * 12) +
          " T1100 -70 L1100 130 Q770 285 600 130 T-100 400Z",
        "url(#aurora)",
        0.19,
      ),
    );
  if (i === 34)
    out += range(740, () => {
      let u = rand() * 1000;
      return disc(
        u,
        300 - u * 0.26 + (rand() + rand() - 1) * 80,
        rand() * 1.5,
        "white",
        rand() * 0.7,
      );
    });
  if (i === 20)
    out += range(10, () =>
      group(
        450 + rand() * 520,
        20 + rand() * 155,
        rand() + 0.4,
        line("M0 0l100 -50", glow, 1.3, 0.76) + disc(0, 0, 2.4, "white"),
      ),
    );
  out += disc(x, y, 245, "url(#fog)") + disc(x, y, 115, "url(#fog)", 0.64);
  if (![21, 34, 35].includes(i))
    out += disc(
      x,
      y,
      radius,
      i === 19 ? ink : night ? "#f7f9ff" : "url(#light)",
    );
  if (i === 19)
    out +=
      line("M677 145a91 91 0 1 1 182 0", glow, 5) +
      disc(847, 100, 29, "url(#fog)");
  if (i === 18)
    out += group(
      x,
      y,
      1,
      line("M-85 -12 C-264 5 -155 32 0 28 S245 5 85 -12", mid, 14) +
        line("M-85 -18 C-260 4 -155 38 0 35 S255 8 85 -14", glow, 3),
      -17,
    );
  if (i === 22) out += disc(634, 91, 36, glow) + disc(623, 80, 34, "#704389");
  if (i === 23)
    out += range(8, (k) => rect(676, 174 + k * 12, 185, 2 + k, mid));
  if (!night)
    out += range(9, () =>
      group(
        rand() * 1000,
        55 + rand() * 130,
        0.45 + rand(),
        path("M0 10 Q90 -5 144 6L230 10Z", "#fff7eb", 0.22),
      ),
    );
  function ridge(base, amp, color, opacity, layer, sharp = false) {
    const steps = sharp ? 21 : 88;
    let d = "M0 420 ";
    for (let n = 0; n <= steps; n++) {
      const u = n / steps;
      const v =
        base +
        amp *
          (0.48 * Math.sin(u * (10 + layer * 2) + i * 2 + layer) +
            0.23 * Math.sin(u * 19 + layer * 2) +
            0.55 * Math.cos((u - x / 1000) * 10) +
            (rand() - 0.5) * (sharp ? 0.77 : 0.13));
      d += "L" + (1000 * u).toFixed(1) + " " + v.toFixed(1);
    }
    return path(d + "L1000 420Z", color, opacity);
  }
  const tree = (a, b, s, c) =>
    group(
      a,
      b,
      s,
      path(
        "M0 -88L-14 -53L-7 -54L-21 -31L-11 -34L-26 -5L-3 -8V0H3V-8L28 -4L10 -34L20 -31L7 -55L13 -53Z",
        c,
      ),
    );
  const palm = (a, b, s) =>
    group(
      a,
      b,
      s,
      path("M-8 0 Q12 -71 -7 -132 Q23 -75 6 0Z", ink) +
        range(9, (k) =>
          group(
            -4,
            -126,
            1,
            path("M0 0Q35 -45 78 -9 Q37 -21 0 0", ink),
            k * 34 - 69,
          ),
        ),
    );
  const bird = (a, b, s) =>
    group(a, b, s, line("M-12 -4Q-4 -5 0 1Q4 -6 13 -7", ink, 2.5));
  if (i !== 23)
    out +=
      ridge(224, 63, far, 0.47, 1, [1, 3, 4, 16, 20].includes(i)) +
      ridge(253, 53, far, 0.81, 2, [1, 4, 21].includes(i));
  if ([1, 4, 20].includes(i))
    out += group(
      528,
      310,
      1,
      path("M-185 0L-39 -106L6 -89L116 -219L221 -78L277 -94L392 0Z", far) +
        path(
          "M10 -92L116 -219L179 -134L130 -160L127 -130L105 -167L69 -112L74 -134Z",
          glow,
          0.87,
        ) +
        path("M116 -219L133 -119L106 -58L240 -4L221 -78Z", ink, 0.36),
    );
  if (i === 3)
    out += range(10, (k) =>
      group(
        50 + k * 101,
        310,
        rand() * 0.6 + 0.56,
        path("M-40 0Q-24 -196 0 -208 Q35 -220 46 0", far),
        k % 2 ? 7 : -5,
      ),
    );
  if (i === 5)
    out += range(7, (k) =>
      rect(0, 220 + 20 * k, 1000, 45, "url(#aurora)", 0.46),
    );
  if (i === 11 || i === 8 || i === 27)
    out += palm(880, 304, 1.38) + palm(932, 310, 0.88) + palm(242, 295, 1.05);
  if (i === 6)
    out += group(
      803,
      305,
      1,
      path("M-23 0L-12 -114H12L23 0Z", "#ffeacc") +
        rect(-12, -134, 24, 19, "#fff8b6") +
        path("M-23 -134L0 -156L23 -134ZM-16 -96H16L19 -65H-19Z", far) +
        path("M-8 -125L-334 -164V-104Z", glow, 0.35) +
        disc(0, -125, 45, "url(#fog)"),
    );
  if (i === 10)
    out += group(
      0,
      180,
      1,
      range(2, (k) => rect(422 + k * 382, -42, 13, 176, ink)) +
        line("M210 58Q330 60 428 -40Q620 140 810 -40Q900 45 1000 55", ink, 5) +
        rect(200, 62, 820, 9, ink) +
        range(24, (k) =>
          rect(
            434 + k * 16,
            -40 + 90 * (1 - Math.pow((k - 11.5) / 12, 2)),
            2,
            102 - 90 * (1 - Math.pow((k - 11.5) / 12, 2)),
            ink,
          ),
        ),
    );
  if ([12, 13, 17].includes(i))
    out += range(45, (k) => {
      let h = 40 + rand() * (i === 17 ? 60 : 141),
        c = k % 3 ? ink : far;
      return group(
        k * 23,
        315 - h,
        1,
        rect(0, 0, 29, h, c) +
          rect(5, -9, 21, 13, c) +
          rect(12, -25, 2, 23, c) +
          range(Math.floor(h / 10) * 3, (n) =>
            rand() > 0.59
              ? rect(
                  4 + 7 * (n % 3),
                  6 + Math.floor(n / 3) * 10,
                  3,
                  5,
                  i === 13 && k % 2 ? "#66ebff" : glow,
                  0.7,
                )
              : "",
          ),
      );
    });
  if (i === 17)
    out += group(
      796,
      290,
      1,
      path(
        "M-70 0Q-17 -45 -3 -221H3Q15 -52 70 0H43Q0 -86 -43 0ZM-38 -60H38V-50H-38ZM-19 -121H19V-111H-19Z",
        ink,
      ) + disc(0, -222, 4, glow),
    );
  if (i === 14)
    out += group(
      801,
      289,
      1,
      range(4, (k) =>
        group(
          0,
          -45 * k,
          1 - 0.092 * k,
          path(
            "M-46 0V-30H46V0H-46M-89 -38Q-55 -27 0 -66Q45 -33 89 -38Q62 -11 -89 -38",
            ink,
          ) + range(7, (n) => rect(-37 + n * 11, -20, 5, 13, glow, 0.86)),
        ),
      ) + rect(-2, -218, 4, 37, ink),
    );
  if (i === 15 || i === 16)
    out += group(
      782,
      300,
      1,
      range(5, (k) =>
        group(
          k * 39 - 78,
          0,
          1,
          rect(-21, -98, 42, 99, ink) +
            (i === 15
              ? disc(0, -98, 21, ink)
              : path("M-24 -98L0 -138L24 -98", ink)) +
            rect(-3, -90, 6, 14, glow, 0.87),
          0,
        ),
      ) +
        rect(-31, -149, 62, 154, ink) +
        (i === 15
          ? disc(0, -148, 31, ink)
          : path("M-36 -149L0 -202L36 -149", ink)) +
        rect(-1, -203, 2, 57, ink),
    );
  if (i === 23)
    out +=
      rect(0, 302, 1000, 120, ink) +
      range(24, (k) => line("M768 302L" + (k * 90 - 520) + " 420", mid, 1.8)) +
      range(12, (k) => rect(0, 302 + k * k, 1000, 2, mid));
  if (i === 25 || i === 29)
    out += range(5, (k) =>
      group(
        [120, 365, 520, 790, 952][k],
        310,
        0.65 + rand() * 0.7,
        path(
          "M-70 0L-46 -41L-24 -47L-16 -139H26L34 -65L58 -58L72 0Z",
          k % 2 ? ink : far,
        ),
      ),
    );
  if (i === 26)
    out += group(
      701,
      315,
      1,
      path("M-205 0L-24 -148H23L218 0Z", ink) +
        path(
          "M-31 -144L-4 -112L-33 -69L0 -101L32 -56L12 -121L36 -139Z",
          "#ff7034",
        ) +
        disc(0, -151, 110, "url(#fog)") +
        range(36, () =>
          disc(rand() * 135 - 67, -146 - rand() * 91, rand() * 2.5, glow),
        ),
    );
  if (i === 28)
    out += group(
      809,
      309,
      1,
      path("M-9 0L-5 -87L-67 -128H-55L0 -103L70 -152L12 -93L10 0Z", ink) +
        range(21, (k) =>
          disc(k * 9 - 83, -133 + 14 * Math.sin(k), 18 + rand() * 14, ink),
        ),
    );
  if (i === 29)
    out += group(
      887,
      308,
      1,
      line(
        "M0 0V-152M0 -51Q-46 -44 -46 -80V-115M0 -84Q38 -83 38 -113V-133",
        ink,
        15,
      ),
    );
  if (i === 30)
    out += range(6, (k) =>
      group(
        410 + k * 85,
        90 + rand() * 128,
        0.34 + rand() * 0.61,
        path(
          "M-9 8C-13 -13 -50 -35 -42 -67C-36 -114 36 -114 42 -67C50 -35 13 -13 9 8Z",
          k % 2 ? glow : "#ed7664",
        ) +
          path("M-4 8Q-37 -86 0 -102Q33 -86 4 8Z", "#fff", 0.4) +
          rect(-8, 12, 16, 11, ink),
      ),
    );
  if (i === 33)
    out += range(3, (k) =>
      group(
        490 + k * 177,
        311,
        0.65 + k * 0.18,
        path("M-23 0L-13 -114H13L23 0Z", ink) +
          range(4, (j) =>
            group(
              0,
              -111,
              1,
              path("M0 0L-6 -72H-22L-7 -13Z", ink),
              j * 90 + 28,
            ),
          ),
      ),
    );
  if (sea) {
    out +=
      rect(0, 304, 1000, 116, "url(#water)") +
      range(148, (k) =>
        rect(
          rand() * 1000,
          304 + rand() * 117,
          rand() * 55,
          rand() * 2,
          glow,
          rand() * 0.17,
        ),
      ) +
      range(28, (k) =>
        rect(
          x - 43 + rand() * 39,
          305 + k * 3.8,
          rand() * 72 + 9,
          1 + rand() * 3,
          glow,
          0.85 - k * 0.029,
        ),
      );
    if (i === 7 || i === 9 || i === 11)
      out += group(
        i === 7 ? 656 : 818,
        337,
        i === 7 ? 1 : 0.7,
        path("M-62 -14H60L37 0H-44Z", ink) +
          path("M-6 -131V-22H-62Z M0 -107L54 -23H0Z", "#ffefd2") +
          rect(-5, -139, 4, 128, ink),
      );
  }
  if (i !== 23) out += ridge(sea ? 382 : 322, 87, ink, 0.88, 3);
  if ([2, 4, 5, 16, 20, 21, 34].includes(i))
    out += range(27, (k) =>
      tree(k * 41, 428, rand() * 0.9 + (k < 13 || k > 21 ? 1.15 : 0.24), ink),
    );
  if ([8, 15, 24, 27].includes(i)) out += palm(980, 435, 1.9);
  if (i === 31)
    out +=
      line("M1020 230Q907 71 671 38M851 86Q835 69 809 0", ink, 13) +
      range(122, () =>
        disc(
          620 + rand() * 383,
          rand() * 95,
          rand() * 13 + 2,
          rand() < 0.4 ? "#ffbad1" : "#fb92c2",
          0.9,
        ),
      ) +
      range(22, () => disc(rand() * 1000, rand() * 318, 3, "#ffd3ef"));
  if (i === 32)
    out += range(167, () => {
      let a = rand() * 1000,
        b = 310 + rand() * 112;
      return (
        line("M" + a + " 420L" + (a - 7) + " " + b, ink, 1.6) +
        disc(a - 7, b, rand() * 5 + 2, rand() < 0.7 ? glow : "#ffac80")
      );
    });
  if (i === 35)
    out += range(37, (k) =>
      group(
        rand() * 1000,
        rand() * 260,
        0.18 + rand() * 0.95,
        disc(0, 0, 65, "url(#fog)") +
          rect(-13, -18, 26, 31, "#ff9861") +
          rect(-8, 4, 16, 7, "#ffea8f"),
        k % 2 ? 12 : -12,
      ),
    );
  if ([1, 6, 7, 9, 14, 15, 24, 25, 28, 29, 32].includes(i))
    out += range(6, () =>
      bird(410 + rand() * 220, 82 + rand() * 63, rand() * 0.7 + 0.4),
    );
  return out + "</svg>";
}
const dir = root + "public/landscapes/";
await mkdir(dir, { recursive: true });
const tiles = [];
for (let i = 0; i < names.length; i++) {
  const input = Buffer.from(landscape(i));
  await writeFile(dir + i + ".svg", input);
  tiles.push({ input, top: Math.floor(i / 6) * 420, left: (i % 6) * 1000 });
}
if (process.argv.includes("--ios")) {
  const { default: sharp } = await import("sharp");
  await sharp({
    create: { width: 6000, height: 2520, channels: 3, background: "#050d24" },
  })
    .composite(tiles)
    .jpeg({ quality: 90 })
    .toFile(root + "../ios/Sources/Landscapes.jpg");
  await writeFile(
    root + "../ios/Sources/Scenery.swift",
    "// Généré par apps/web/landscapes.mjs --ios\nenum Scenery {\n    static let names = " +
      JSON.stringify(names, null, 4) +
      "\n}\n",
  );
}
