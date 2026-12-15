// Dessins panoramiques Eventy. Génération déterministe au build, rien à charger depuis un tiers.
import {existsSync} from "node:fs";
import { copyFile, mkdir, writeFile } from "node:fs/promises";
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
  "Feux sur la baie",
  "Bal sous les pins",
  "Grande roue",
  "Scène laser",
  "Bouquet final",
  "Guinguette",
  "Baleine bleue",
  "Ballet de méduses",
  "Récif de corail",
  "Raies manta",
  "Nautile",
  "Tortue de jade",
  "Torii au levant",
  "Venise dorée",
  "Cyclades",
  "Viaduc alpin",
  "Dirigeable",
  "Pont de bambou",
  "Nymphéas",
  "Champ de lavande",
  "Roseraie",
  "Papillons",
  "Bambous",
  "Tournesols",
  "Prisme",
  "Sillage polaire",
  "Or liquide",
  "Disque vinyle",
  "Vitrail",
  "Soie céleste",
  "Île suspendue",
  "Porte des étoiles",
  "Train de nuit",
  "Cité des nuages",
  "Observatoire",
  "La grande vague",
  ...["Fjord","Médina","Régate","Pinède","Orbite","Cime","Club","Prairie","Skyline","Marée","Rosace","Envol libre","Ruban"].flatMap(name=>["à l’aube","opale","solaire","du soir","nocturne","polaire"].map(t=>name+" "+t)),
 ...["Tokyo Midnight","Riviera","Paris Lumière","Éclipse","Sakura","Grand Hôtel","Cosmos","Ibiza","Neige éternelle","Liquid Metal","Champagne","Aurora","Kyoto","Amalfi","Londres","Lune de sang","Magnolia","Opéra","Andromède","Palm Springs","Dolomites","Ondes","Rosé","Grand Nord","Feux de Seine"].flatMap(f=>["Ambre","Lilas","Minuit","Azur","Corail","Perle"].map(t=>f+" · "+t)),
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
  "070c2c 2747a0 ffc685 362c72 090d2d",
  "151035 4752a6 ffd78a 34335c 071632",
  "33153c de536b fff09c 741f5d 230e31",
  "090828 5720ad 4dffe8 190d4b 090522",
  "15082e 861f6e ffb099 541364 140620",
  "151d39 368b9b ffc174 243e55 081632",
  "096891 044476 88ecfe 0a3268 021533",
  "1b245c 521d84 ffb4fa 321356 0b0d35",
  "0ea9ad 036998 ff998a 185273 071535",
  "066779 0b3966 dbffff 072e4b 040e28",
  "143051 116394 ffe1b3 0c3458 011126",
  "087d8d 11757a afffc9 004866 031b33",
  "722445 e96167 fff0b1 772e51 281431",
  "413c69 e88a65 ffe196 874669 241736",
  "2d6195 73cdf5 fff1c7 3b75b3 0b2f6d",
  "28365c ca7f7d ffe1a2 5c4c6c 131934",
  "173f72 f9827c fff3b4 824d74 321739",
  "042941 398772 ffd692 175256 061f36",
  "1d3056 377f95 ffd6dc 264561 0c203e",
  "361556 eb7c87 fff9bc 7c478c 24143e",
  "281543 984e81 ffc4ae 63264e 230c30",
  "17235c 795ada fbe38d 352a7c 151437",
  "082336 59a574 f1ffb5 235948 092431",
  "702442 f9874d fff1a6 7d3036 271833",
  "050920 252956 e6feff 161743 090a24",
  "061939 194283 5fffee 153759 000d24",
  "170e23 71372b ffe692 381d24 190f26",
  "270942 d32880 ffefbc 451361 110823",
  "132247 44489a ffc989 392c60 0a1028",
  "071946 6c57bc b1eeff 262866 160d40",
  "0c355f 648dbc ffeab6 385d91 111d44",
  "1e124a a45cca f9caff 402580 100c33",
  "090f37 494ca1 ffe195 343370 070d2b",
  "28327a e890bc fff2ca 834e94 2f2459",
  "01153a 295399 ffc99c 182756 060e28",
  "0c3f6b 57aad1 ffd098 114987 051d45",
];
function auraArt(i){
 const family=Math.floor((i-72)/6),v=i%6
 let state=i*781
 const rnd=()=>((state=state*16807%2147483647)/2147483647)
 const seq=(n,fn)=>Array.from({length:n},(_,k)=>fn(k)).join("")
 const [dark,sky,gold,far,ink]=colors[(family*5+v*13)%72].split(" ").map(x=>"#"+x)
 const sunX=667+v*42,sunY=110+v*13
 const circle=(x,y,r,c,a=1)=>'<circle cx="'+x+'" cy="'+y+'" r="'+r+'" fill="'+c+'" opacity="'+a+'"/>'
 const rect=(x,y,w,h,c,a=1)=>'<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" fill="'+c+'" opacity="'+a+'"/>'
 const path=(d,c,a=1)=>'<path d="'+d+'" fill="'+c+'" opacity="'+a+'"/>'
 const line=(d,c,w,a=1)=>'<path d="'+d+'" stroke="'+c+'" stroke-width="'+w+'" opacity="'+a+'" fill="none"/>'
 const group=(x,y,s,body,angle=0)=>'<g transform="translate('+x+' '+y+') rotate('+angle+') scale('+s+')">'+body+'</g>'
 const gradient=(id,a,b)=>'<linearGradient id="'+id+'" x2="0%" y2="100%"><stop stop-color="'+a+'"/><stop offset="1" stop-color="'+b+'"/></linearGradient>'
 let svg='<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="420" viewBox="0 0 1000 420"><defs>'+gradient("sky",dark,sky)+gradient("sea",sky,ink)+'<radialGradient id="halo"><stop stop-color="'+gold+'"/><stop offset="1" stop-color="'+gold+'" stop-opacity="0"/></radialGradient></defs>'+rect(0,0,1000,420,"url(#sky)")+circle(sunX,sunY,325,"url(#halo)",0.86)
 svg+=seq(96,()=>circle(rnd()*1000,rnd()*272,rnd()*1.5,"#fff",rnd()*.85))
 const sun=circle(sunX,sunY,32+v*4,gold)+circle(sunX,sunY,57+v*3,"url(#halo)")
 const range=(base,height,c,a=1)=>path("M-60 440 "+seq(24,j=>"L"+(j*48-50)+" "+(base-rnd()*height))+"V440Z",c,a)
 const sea=()=>rect(0,292,1000,128,"url(#sea)")+seq(112,()=>{let h=rnd()*118;return rect(sunX+(rnd()-.55)*(h*1.3+55),295+h,8+rnd()*54,1+rnd()*2,gold,(1-h/120)*rnd()*.88)})
 const pine=(x,y,s,c)=>group(x,y,s,rect(-3,-8,6,16,c)+seq(4,j=>path("M0 "+(-100+j*17)+"l"+(12+j*4)+" 37h-"+(24+j*8)+"Z",c)))
 if(family>=13){
 const motif=(family-13)%12,late=family>=25
 const dots=(cx,cy,w,h,n)=>seq(n,()=>circle(cx+rnd()*w,cy+rnd()*h,1+rnd()*2,gold,rnd()))
 const lights=seq(80,j=>rect(j*13,282+rnd()*21,6,2,gold,rnd()))
 const palm=(x,y,n)=>group(x,y,n,line("M0 0Q35 -100 0 -208",ink,10)+seq(13,k=>group(0,-208,1,path("M0 0 Q54 -82 113 6 Q64 -19 0 0",ink),k*28)),v*5-15)
 const petal=(x,y,s)=>group(x,y,s,seq(5,j=>group(0,0,1,path("M0 0Q-16 -23 -4 -23L0 -19L4 -23Q17 -20 0 0",j%2?gold:"#ffb5d5",.87),j*72))+circle(0,0,3,sky),rnd()*180)
 if(![3,5,6,9,10,11].includes(motif))svg+=sun+range(319,144,far,.44)
 switch(motif){
 case 0:
 svg+=seq(22,k=>{let h=50+rnd()*184,x=k*47;return rect(x,h,44,380,ink)+seq(12,a=>rect(x+3,h+8+a*13,34,2,sky,rnd()))+rect(x+29,h+19,10,83,k%2?"#ff5db4":gold,.74)+seq(5,a=>rect(x+32,h+25+a*15,4,7,ink))})
 +rect(0,304,1000,130,far)+seq(68,j=>line("M"+j*16+" 308l"+(j-36)*9+" 122",j%2?sky:gold,2+rnd()*4,.36))+seq(80,()=>rect(rnd()*1000,280+rnd()*21,34,2,gold,.78))+seq(100,()=>line("M"+rnd()*1000+" "+rnd()*420+"l-9 24",gold,1,.29))
 if(late)svg+=group(sunX,275,1,seq(4,j=>path("M-90 "+(-j*49)+"l90 -48 90 48h-35v36h-110v-36Z",ink))+rect(-3,-230,6,180,ink))
 break
 case 1:svg+=sea()+seq(21,k=>{let x=970-k*14,y=67+k*10;return rect(x,y,300,30,k%3?far:ink)+rect(x+4,y,31,22,gold,.74)+rect(x+15,y+4,7,9,ink)})+seq(5,k=>group(100+rnd()*570,310+rnd()*70,.25+rnd(),path("M-40 0H44L29 10H-25ZM-3-7V-83L-38-7Z",gold)+path("M3-6V-67L26-6Z",ink)));break
 case 2:svg+=seq(44,j=>rect(j*24,197+rnd()*55,25,130,far))+lights+sea()
 if(!late||family===37)svg+=group(sunX,291,1.1,path("M-76 0Q-16-68-8-189L0-240 8-189Q16-68 76 0H44Q0-60-44 0ZM-46-53H46v9h-92ZM-23-125h46v7h-46Z",ink)+line("M-56 0Q-12-85 0-224Q12-85 56 0",gold,1.8)+circle(0,-240,4,gold))
 else svg+=group(sunX,309,1,rect(-39,-209,78,230,ink)+path("M-46-209L0-296L46-209Z",ink)+circle(0,-160,27,gold)+line("M-12-173L0-160V-180",ink,4))
 svg+=seq(6,j=>path("M"+(j*185-80)+" 306h185v59q-88-85-185 0Z",ink))+dots(0,297,1000,8,90)
 if(family===37)svg+=seq(6,j=>group(rnd()*970,rnd()*160,.3+rnd()*.6,seq(30,k=>group(0,0,1,line("M0 23Q12 50 0 94",gold,2),k*12))))
 break
 case 3:svg+=group(sunX,161,1,circle(0,0,219,"url(#halo)")+seq(150,k=>group(0,0,1,line("M0 79L0 "+(99+rnd()*59),late?"#ff6c48":gold,rnd()*3,.55),k*2.4))+circle(0,0,93,gold)+circle(-5-v*4,2,92,late?"#5c182c":ink))+range(420,112,ink,.98);break
 case 4:svg+=line("M1040 389Q882 55 556 87M871 165Q853 50 941-17M754 97L702-18",ink,18)+seq(150,()=>petal(545+rnd()*469,rnd()*156,.25+rnd()*.72))+seq(40,()=>petal(rnd()*990,115+rnd()*305,.1+rnd()*.32));break
 case 5:svg+=seq(7,k=>group(96+k*148,0,.64+rnd()*.67,line("M0 0V142",gold,3)+seq(11,j=>line("M"+(j*11-55)+" 142v"+(48+70*Math.sin(j*Math.PI/10)),gold,3,.83)+circle(j*11-55,190+70*Math.sin(j*Math.PI/10),6,gold))+circle(0,194,133,"url(#halo)")))+seq(8,j=>path("M"+j*140+" 421v-99q70-108 140 0v99Z",ink,.77));break
 case 6:svg+=seq(12,k=>group(sunX,190,.33+.083*k,'<ellipse rx="255" ry="76" stroke="'+gold+'" stroke-width="1" opacity=".6" fill="none"/>',-36+v*7))+group(sunX,190,1,circle(0,0,83,"url(#sea)")+circle(32,18,57,ink,.48)+circle(-126,-98,21,gold))+dots(0,0,1000,420,210);break
 case 7:svg+=sea()+palm(922,410,1.5)+palm(138,400,1.2)+palm(489,411,.72)+path("M0 345Q529 412 1000 355V420H0Z",ink);break
 case 8:svg+=seq(10,j=>group(j*112,391,.46+rnd()*.84,path("M-150 0L0-255 152 0Z",ink)+path("M0-255L59-155 15-181 -2-142 -32-193 -53-161Z",gold)))+seq(25,j=>pine(j*41,402,.56+rnd(),far))+dots(0,0,1000,420,176);break
 case 9:svg+=seq(95,j=>line("M-20 "+j*5+"C387 "+(-195+j*1.1)+" 583 "+(599-j*9)+" 1060 "+(100+v*16+110*Math.sin(j/26)),j%7?gold:ink,1+j%4,.54));break
 case 10:svg+=seq(180,()=>{let x=rnd()*1000,y=rnd()*420,r=rnd()**3*40+2;return circle(x,y,r,gold,.13)+circle(x-r*.36,y-r*.36,r*.23,gold,.77)})+seq(2,j=>group(sunX-105+j*146,304,.94,line("M-39-187Q-38-58 0-58Q38-58 39-187ZM0-58V29M-36 29H36",gold,3)+path("M-32-150H32Q20-70 0-65Q-23-73-32-150",gold,.62),j?12:-12));break
 case 11:svg+=seq(98,k=>line("M-10 "+(65+k)+"Q350 "+(403-k*2)+" 667 "+(110+Math.sin(k/54)*142)+"T1044 "+(65+k*2),k%2?gold:"#69ffc6",3,.19))+range(389,116,ink,.96)+seq(33,j=>pine(j*32,420,.44+rnd()*.7,ink));break
 }
 return (svg+rect(0,0,1000,420,dark,.08)+'</svg>').replace(/(\d+\.\d{2})\d+/g,"$1")
 }
 if(![4,6,10,12].includes(family))svg+=sun+range(289,125,far,.45)+range(329,100,far,.8)
 switch(family){
 case 0:svg+=range(318,112,ink,.64)+sea()+path("M0 140L202 222L380 208L511 315L0 372ZM1000 216L915 251L851 322L1000 353Z",ink)+seq(16,j=>pine(j*27,265+rnd()*47,0.3+rnd()*.8,ink));break
 case 1:svg+=seq(15,k=>{let h=148+rnd()*162,x=k*73;return rect(x,h,78,300,ink)+circle(x+39,h,36,ink)+rect(x+35,h-50,4,36,ink)+seq(4,j=>rect(x+10+j*16,h+23,7,23,gold,rnd()))})+seq(34,k=>circle(k*30,62+45*Math.sin(k*.26+v),2+rnd()*3,gold));break
 case 2:svg+=sea()+seq(5+v,j=>{let x=380+rnd()*580;return group(x,298+rnd()*68,0.4+rnd(),path("M-36 0H35L24 9H-24Z",ink)+path("M0 -3V-93L-32 -3ZM4 -66L30 -4H4Z",gold,.94))});break
 case 3:svg+=seq(4,j=>seq(26,k=>pine(k*40,290+j*49+rnd()*42,.5+rnd()*(j+1)*.52,j>1?ink:far)));break
 case 4:svg+=group(sunX,174,1,circle(0,0,99,"url(#sea)")+seq(12,j=>'<ellipse rx="'+(149+j*5)+'" ry="'+(25+j*1.3)+'" stroke="'+gold+'" fill="none" opacity=".55"/>'),-39+v*14)+seq(5,()=>circle(rnd()*530,rnd()*220,6+rnd()*24,sky))+range(419,110,ink);break
 case 5:svg+=seq(7,k=>{let x=k*169,y=90+rnd()*150;return group(x,y,.8+rnd()*.6,path("M0 0L212 340H-211Z",far)+path("M0 0L212 340H65Z",ink,.7)+path("M0 0L56 90L19 67L3 88L-18 51L-51 82Z",gold,.8))});break
 case 6:svg+=seq(14,j=>path("M"+j*78+" 0l32 0L"+(500+Math.sin(j+v)*425)+" 345Z",j%2?gold:sky,.19))+seq(72,j=>rect(j*14,328-rnd()*139,10,322,j%3?ink:gold,.77))+rect(0,328,1000,92,ink);break
 case 7:svg+=seq(3,j=>path("M0 "+(291+j*42)+"Q300 "+(195+j*64)+" 612 "+(298+j*45)+"T1040 259V440H0Z",j===2?ink:far,.76))+seq(76,()=>{let x=rnd()*1000;return group(x,323+rnd()*106,.24+rnd()*.67,line("M0 63Q-8 43 0 0",ink,3)+seq(6,k=>group(0,0,1,circle(0,11,8,gold,.82),k*60))+circle(0,0,5,sky))});break
 case 8:svg+=seq(23,j=>{let x=j*44,h=70+rnd()*197;return rect(x,h,42,270,ink)+rect(x+19,h-30,3,33,ink)+seq(44,k=>rect(x+5+k%4*9,h+7+Math.floor(k/4)*15,4,7,gold,rnd()*.7))})+sea();break
 case 9:svg+=sea()+seq(17,j=>line("M0 "+(285+j*6)+" Q500 "+(445+j*3)+" 727 "+(240+j*4)+" T1080 "+(201+j*11),j%3?ink:gold,5+rnd()*9,.65));break
 case 10:svg+=group(sunX,195,1,seq(12+v*2,k=>group(0,0,1,line("M0 0Q-104 -129 0 -208Q104 -129 0 0",gold,3,.65)+circle(0,-153,12,sky),360*k/(12+v*2)))+circle(0,0,49,gold));break
 case 11:svg+=seq(8+v,k=>group(110+rnd()*856,51+rnd()*194,.3+rnd()*.8,path("M-7 51Q-68 -19 0 -32Q68 -19 7 51Z",k%2?gold:ink)+path("M0 -31Q-30 0 0 49Q30 0 0 -31",sky)+rect(-7,56,14,9,ink)))+range(418,100,ink);break
 case 12:svg+=seq(93,k=>line("M-10 "+(80+k*3)+"C410 "+(506-k*7)+" 669 "+(-209+v*48+k*7)+" 1090 "+(95+Math.sin(k/30)*252),k%3?gold:sky,k%6?1:3,.54));break
 }
 return (svg+rect(0,0,1000,420,dark,.08)+'</svg>').replace(/(\d+\.\d{2})\d+/g,"$1")
}
function landscape(i) {
  if(i>=72)return auraArt(i);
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
  const x =
    i >= 36
      ? [38, 41, 48, 50, 51, 52, 53, 66, 68, 69, 70, 71].includes(i)
        ? 618
        : 768
      : [6, 8, 9, 10, 14, 15, 16, 17, 26, 27, 28, 29, 30, 31, 33, 35].includes(
            i,
          )
        ? 632
        : 768;
  const y = [1, 7, 23, 24, 28, 29].includes(i) ? 202 : 145;
  const radius = [18, 19, 23, 24, 28].includes(i) ? 90 : 49 + (i % 4) * 6;
  const sea =
    [36, 38, 40, 41, 48, 49, 50, 53, 54, 67, 70, 71].includes(i) ||
    (i < 24 && ![1, 3, 4, 5, 14, 16, 20, 21, 23].includes(i)) ||
    [27, 31, 33, 35].includes(i);
  const night =
    (i >= 36 && i <= 41) ||
    [66, 67, 68, 69, 70].includes(i) ||
    [0, 2, 9, 12, 13, 16, 17, 18, 19, 20, 21, 22, 23, 34, 35].includes(i);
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
    gradient(
      "mist",
      [
        ["#fff", 0.8],
        [glow, 0.3],
        [glow, 0],
      ],
      true,
    ) +
    gradient("shade", [
      [far, 0],
      [ink, 0.94],
    ]) +
    gradient("silk", [
      ["#fff", 1],
      [glow, 1],
      [mid, 1],
    ]) +
    gradient("reef", [
      [mid, 0],
      [top, 1],
    ]) +
    "</defs>" +
    rect(0, 0, 1000, 325, "url(#sky)") +
    rect(0, 325, 1000, 95, ink);
  const R = range,
    B = rect,
    D = disc,
    P = path,
    L = line,
    G = group,
    W = "#fffaf4",
    A = "url(#mist)",
    H = "url(#fog)",
    Z = "url(#shade)",
    S = "url(#silk)",
    tau = Math.PI * 2;
  let extra = i * 921 + 932;
  const r = () => (extra = (extra * 16807) % 2147483647) / 2147483647;
  const oval = (a, b, w, h, c, o = 1) =>
    '<ellipse cx="' +
    a +
    '" cy="' +
    b +
    '" rx="' +
    w +
    '" ry="' +
    h +
    '" opacity="' +
    o +
    '" fill="' +
    c +
    '"/>';
  const star = (a, b, s, c = W) =>
    G(a, b, s, P("M0 -12Q1 -1 9 0Q1 1 0 12Q-1 1 -9 0Q-1 -1 0 -12", c));
  const arc = (a, b, dx, dy) =>
    "M" + a + " " + b + "q" + dx + " " + dy + " " + dx * 2 + " 0";
  const surface = (cx) =>
    oval(cx, 324, 215, 22, H, 0.45) +
    R(55, (k) => {
      let a = cx + (r() - 0.5) * (48 + k * 2.7),
        b = 305 + k * 1.9;
      return oval(a, b, 2 + r() * 22, 0.38 + r() * 1.14, W, 0.4 + r() * 0.45);
    }) +
    R(8, (k) => star(cx + r() * 85 - 40, 309 + r() * 47, 0.3 + r() * 0.44));
  const bulb = (a, b, s) =>
    G(a, b, s, D(0, 0, 36, H, 0.52) + D(0, 0, 7, glow) + D(-1, -1, 4, W));
  const festoon = (a, b, c, slump) =>
    L(arc(a, b, (c - a) / 2, slump), ink, 2.4) +
    R(14, (k) => {
      let u = (k + 0.5) / 14;
      return bulb(a + (c - a) * u, b + slump * 2 * u * (1 - u) + 5, 0.72);
    });
  const spark = (a, b, s, c) =>
    G(
      a,
      b,
      s,
      D(0, 0, 167, H, 0.28) +
        R(44, (k) => {
          let t = (k * tau) / 44,
            v = 52 + r() * 53,
            u = Math.cos(t) * v,
            w = Math.sin(t) * v;
          return (
            L(
              "M" +
                u * 0.25 +
                " " +
                w * 0.25 +
                "Q" +
                u +
                " " +
                w +
                " " +
                u * 1.19 +
                " " +
                (w + 32),
              c,
              r() * 2 + 0.7,
              0.64,
            ) + D(u * 1.19, w + 32, r() * 2 + 1, W)
          );
        }) +
        R(18, () => star(r() * 162 - 81, r() * 151 - 73, r() * 0.56, c)),
    );
  const flower = (a, b, s, c, n = 8) =>
    G(
      a,
      b,
      s,
      R(n, (k) =>
        G(
          0,
          0,
          1,
          P("M0 0Q-17 -23 0 -32Q17 -22 0 0", c, 0.95) +
            L("M0 0V-22", W, 1, 0.4),
          (k * 360) / n,
        ),
      ) + D(0, 0, 6, "#ffc467"),
    );
  const fish = (a, b, s, c) =>
    G(a, b, s, P("M-28 0Q-4 -21 19 -3L30 -12L27 0L30 12L19 3Q-5 21 -28 0", c));
  const peaks = (a, b, s, c) =>
    G(
      a,
      b,
      s,
      P(
        "M-135 0L-104 -24L-62 -40L-18 -117L0 -126L20 -92L53 -38L95 -29L140 0Z",
        c,
      ) +
        P(
          "M-66 -40L-18 -117L0 -126L20 -92L36 -67L2 -88L-3 -73L-23 -91Z",
          W,
          0.65,
        ) +
        P("M0 -126L-12 -52L16 -29L-8 0H140L53 -38Z", ink, 0.29),
    );
  const house = (a, b, s, c) =>
    G(
      a,
      b,
      s,
      B(-37, -44, 74, 45, c) +
        P("M-45 -43L-6 -74H14L47 -43", ink) +
        B(-32, -40, 63, 2, glow) +
        R(3, (k) => B(k * 22 - 28, -30, 10, 17, glow)) +
        D(0, -29, 46, H, 0.36),
    );
  const arch = (a, b, s, c) =>
    G(
      a,
      b,
      s,
      P("M-51 0V-98a51 51 0 0 1 102 0V0H39V-98a39 39 0 0 0 -78 0V0Z", c),
    );
  const stars = R(99, () =>
    D(r() * 1000, r() * 300, 0.52 + r() * 1.4, W, 0.15 + r() * 0.7),
  );
  out +=
    oval(x, 222, 491, 212, H, 0.57) +
    oval(514, 258, 665, 80, A, 0.38) +
    R(11, (k) => {
      const a = r() * 1160 - 100,
        b = 67 + r() * 152;
      return G(
        a,
        b,
        0.4 + r(),
        oval(0, 0, 168, 4 + r() * 17, A, 0.26) +
          P("M-110 3Q-34 2 -12 -3T32 -4Q54 0 130 2Z", glow, 0.19),
        -2 - r() * 7,
      );
    }) +
    R(12, () => {
      let a = 460 + r() * 528,
        b = 10 + r() * 153;
      return D(a, b, 13, H, 0.5) + star(a, b, 0.14 + r() * 0.4);
    });
  if (i === 21)
    out += R(88, (k) =>
      G(
        45 + k * 11,
        70 + Math.sin(k / 9) * 50,
        1,
        P("M0 0l38 -145h23L6 46Z", H, 0.24),
      ),
    );
  if (i === 18)
    out += G(
      x,
      y,
      1,
      oval(0, 0, 187, 39, glow, 0.47) +
        oval(0, 0, 162, 28, mid) +
        oval(0, 0, 143, 23, glow, 0.37),
      -17,
    );

  const backdrop = out.slice(0, out.indexOf("</defs>") + 7);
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
  if (![21, 34, 35, 36, 37, 39, 40, 67].includes(i))
    out += disc(
      x,
      y,
      radius,
      i === 19
        ? ink
        : i === 18
          ? "url(#silk)"
          : night
            ? "#f7f9ff"
            : "url(#light)",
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
  if (i === 2 || i === 5)
    out += house(748, 303, 0.57, ink) + house(689, 304, 0.37, far);
  if ([17, 10, 12, 13, 36, 38, 40, 41, 49, 70].includes(i))
    out += R(88, () => bulb(r() * 1000, 296 - r() * 6, 0.11 + r() * 0.21));
  if (i === 16)
    out +=
      L("M782 92V40", ink, 3) +
      P("M783 40q22 -12 47 4q-5 10 5 17q-30 -15 -52 0", glow);
  if (i === 6)
    out +=
      L("M784 193H821M790 170H816M790 171V190M816 171V190", ink, 3) +
      R(3, (k) => B(798, 212 + 29 * k, 8, 12, ink));
  if (i === 18)
    out += R(2, (k) =>
      G(
        x,
        y,
        1,
        L(
          "M-89 2C-219 23 -128 " +
            (53 + 4 * k) +
            " 10 " +
            (44 + 4 * k) +
            "Q216 28 90 -7",
          W,
          1.3,
          0.57,
        ),
        -17,
      ),
    );
  if (i === 19) out += star(853, 111, 1.48) + D(853, 111, 36, A);
  if ([1, 4, 20].includes(i))
    out += peaks(336, 300, 1.12, far) + peaks(923, 300, 0.89, far);
  if (i === 3)
    out += R(3, (k) => house(540 + k * 69, 304, 0.42 + k * 0.11, ink));
  if (i === 26)
    out += R(5, (k) => D(685 + k * 13, 155 - k * 26, 47 + k * 9, H, 0.33));
  if (i === 31)
    out += R(32, () =>
      flower(
        636 + r() * 358,
        r() * 82,
        r() * 0.36 + 0.18,
        r() > 0.5 ? "#ffe6e4" : "#ff8eac",
        5,
      ),
    );
  if (i === 35)
    out += R(12, (k) =>
      G(
        390 + r() * 567,
        40 + r() * 195,
        0.4 + r() * 0.7,
        D(0, 0, 45, H) +
          B(-12, -15, 24, 30, "#ff9b40") +
          B(-8, -11, 16, 24, "#ffeb8f") +
          B(-11, 14, 22, 3, ink),
        k * 6 - 30,
      ),
    );
  if (i === 36 || i === 40)
    out +=
      spark(763, 140, 1.16, glow) +
      spark(514, 110, 0.65, W) +
      spark(930, 122, 0.53, "#96ffff") +
      R(i === 40 ? 6 : 1, (k) =>
        spark(
          112 + k * 109,
          180 + r() * 95,
          0.24 + r() * 0.36,
          k % 2 ? W : "#ffc654",
        ),
      ) +
      R(37, (k) => {
        let h = r() * 56;
        return (
          B(k * 28, 305 - h, 31, h, ink) + B(k * 28 + 10, 308 - h, 3, 6, glow)
        );
      });
  if (i === 37 || i === 41)
    out +=
      R(8, (k) => tree(175 + k * 116, 339, k % 2 ? 2.36 : 1.55, ink)) +
      festoon(50, 5, 700, 252) +
      festoon(428, 0, 1070, 220) +
      festoon(624, -10, 1010, 95) +
      R(29, () => bulb(60 + r() * 900, 150 + r() * 139, r() * 0.47)) +
      (i === 41
        ? house(788, 305, 1.44, ink) + house(889, 305, 0.96, far)
        : R(6, (k) =>
            G(
              330 + k * 116,
              320,
              r() * 0.53 + 0.7,
              P("M-75 0L0 -107L75 0Z", ink) +
                P("M-41 0L0 -104L16 0", glow) +
                D(-21, -15, 55, H),
            ),
          ));
  if (i === 38)
    out += G(
      771,
      164,
      1,
      L("M-61 152L0 -5L68 151", ink, 14) +
        R(24, (k) =>
          G(
            0,
            0,
            1,
            L("M0 0V-116", W, 1, 0.65) +
              bulb(0, -118, 0.88) +
              B(-7, -136, 14, 10, ink) +
              B(-5, -135, 10, 4, glow),
            k * 15,
          ),
        ) +
        L("M-118 0a118 118 0 1 0 236 0a118 118 0 1 0 -236 0", glow, 3) +
        bulb(0, 0, 2.4),
    );
  if (i === 39)
    out +=
      R(21, (k) =>
        G(
          749,
          320,
          1,
          P("M0 0L-15 -510H15Z", k % 3 ? glow : "#ff78dd", 0.28),
          k * 7 - 70,
        ),
      ) +
      R(13, (k) => G(747, 323, 1, L("M0 0V-520", W, 1.6, 0.6), k * 11 - 66)) +
      R(15, (k) => {
        let h = 65 + r() * 123;
        return (
          B(506 + k * 33, 340 - h, 26, h, ink) +
          B(510 + k * 33, 342 - h, 18, 4, glow)
        );
      }) +
      D(755, 248, 136, A) +
      B(677, 244, 154, 90, ink) +
      L("M677 244H831", W, 3);
  if (i >= 42 && i < 48) {
    out =
      backdrop +
      B(0, 0, 1000, 420, "url(#sky)") +
      B(0, 0, 1000, 420, Z) +
      oval(700, 0, 580, 310, A, 0.93) +
      R(12, (k) =>
        G(
          434 + 47 * k,
          -10,
          1,
          P("M0 0H19L-65 465H-118Z", W, r() * 0.094 + 0.025),
          k * 3 - 22,
        ),
      ) +
      stars +
      R(23, (k) =>
        fish(85 + r() * 467, 94 + r() * 181, 0.12 + r() * 0.41, ink),
      ) +
      R(16, (k) =>
        L(
          "M" + (477 + r() * 480) + " " + (64 + r() * 303) + "a5 5 0 1 0 7 0",
          W,
          1,
          0.37,
        ),
      );
    if (i === 42)
      out += G(
        697,
        188,
        1,
        P(
          "M-211 -27C-176 -82 -47 -94 66 -21Q118 7 163 -64Q162 -105 99 -127Q167 -134 189 -92Q224 -128 265 -114Q213 -94 192 -54Q146 54 18 58Q-2 89 -68 106L-42 61Q-183 69 -211 -27",
          ink,
        ) +
          P("M-210 -20Q-160 25 -15 45Q-154 89 -210 -20", glow, 0.57) +
          D(-127, -3, 3, W) +
          L("M-182 6Q-133 51 -43 48M-160 28Q-136 49 -82 51", glow, 2),
        -9,
      );
    if (i === 43)
      out += R(6, (k) =>
        G(
          [548, 345, 674, 935, 845, 745][k],
          [152, 80, 61, 163, 66, 156][k],
          k === 5 ? 1.18 : 0.25 + r() * 0.46,
          D(0, 0, 145, H, 0.6) +
            R(10, (j) =>
              L(
                "M" + (j * 13 - 58) + " 0q-34 46 0 81t-23 84",
                j % 2 ? glow : W,
                1 + r() * 3,
                0.62,
              ),
            ) +
            P("M-78 3C-76 -96 76 -96 78 3Q36 18 -78 3", S, 0.85) +
            oval(0, 2, 76, 15, glow, 0.65) +
            D(0, -32, 41, A),
          r() * 38 - 18,
        ),
      );
    if (i === 44)
      out += R(13, (k) =>
        G(
          380 + r() * 550,
          47 + r() * 196,
          0.33 + r(),
          fish(0, 0, 1, k % 2 ? "#ff9442" : glow) +
            L("M-12 -9V9M5 -9V9", W, 4) +
            D(-19, -3, 1.8, ink),
          r() * 31 - 15,
        ),
      );
    if (i === 45)
      out += R(3, (k) =>
        G(
          466 + k * 186,
          105 + 59 * (k % 2),
          0.42 + k * 0.33,
          P(
            "M-142 -62Q-73 -14 -22 -23L-11 -52L0 -28L17 -48L20 -19Q96 -14 155 -64Q73 42 13 40L0 152L-3 39Q-92 33 -142 -62",
            ink,
          ) + P("M-101 -31Q-19 0 99 -21Q-13 31 -101 -31", far, 0.7),
          k * 18 - 33,
        ),
      );
    if (i === 46)
      out += G(
        732,
        189,
        1,
        D(0, 0, 163, H) +
          D(0, 0, 108, S) +
          R(18, (k) =>
            G(0, 0, 1, P("M0 0Q-54 -66 0 -108Q-16 -57 0 0", far, 0.83), 20 * k),
          ) +
          L(
            "M-100 -40C-142 81 44 154 80 38C126 -94 -84 -104 -62 12C-51 88 60 59 39 -5C23 -44 -37 -24 -20 11Q-9 30 9 10",
            W,
            6,
          ),
      );
    if (i === 47)
      out += G(
        718,
        167,
        1,
        P(
          "M-75 -30Q-105 -120 -177 -113L-100 -15L-105 27L-161 62Q-109 83 -54 45L61 29Q111 114 168 104L99 8L134 -9L99 -22Q136 -74 126 -89L43 -42Z",
          ink,
        ) +
          oval(-109, -4, 40, 23, ink) +
          D(-133, -11, 2, W) +
          oval(0, 0, 102, 58, ink) +
          R(3, (k) =>
            G(
              -51 + k * 51,
              0,
              1,
              P("M0 -37L23 -22V22L0 37L-23 22V-22Z", glow, 0.62),
            ),
          ),
        -17,
      );
    out += R(15, (k) =>
      G(
        38 + k * 73,
        416,
        0.36 + r() * (i === 44 ? 1.75 : 1),
        L(
          "M0 0Q-13 -50 2 -103M-3 -38Q38 -59 22 -95M-4 -46Q-39 -74 -26 -106M-24 -64L-49 -82M21 -70L46 -96",
          i === 44 && k % 2 ? glow : ink,
          9,
        ),
        r() * 48 - 24,
      ),
    );
  }

  if (i === 48)
    out += G(
      768,
      306,
      1,
      P("M-91 0L-80 -190H-62L-65 0ZM60 0L63 -190H82L92 0Z", ink) +
        B(-112, -145, 224, 13, ink) +
        P("M-142 -205Q0 -171 142 -205L126 -177Q0 -152 -126 -177Z", ink) +
        B(-11, -187, 22, 47, ink) +
        B(-5, -172, 10, 20, glow) +
        L("M-72 -128Q0 -93 72 -128", ink, 3) +
        R(7, (k) =>
          G(
            -54 + k * 18,
            -126 + 16 * Math.sin(((k + 1) * Math.PI) / 8),
            1,
            P("M0 0L-6 15L5 12L2 25", W),
          ),
        ),
    );
  if (i === 49)
    out +=
      R(20, (k) => {
        let h = 45 + r() * 78;
        return G(
          k * 53,
          304,
          1,
          B(0, -h, 54, h, k % 3 ? ink : far) +
            P("M-6 0L23 -22L59 0", ink).replace(
              "<path ",
              '<path transform="translate(0 ' + -h + ')" ',
            ) +
            R(4, (j) => B(j * 12 + 4, -h + 16, 6, 16, glow)),
        );
      }) +
      G(
        833,
        258,
        1.3,
        B(-14, -108, 28, 145, ink) +
          P("M-18 -106L0 -179L18 -106", ink) +
          B(-9, -94, 18, 21, glow) +
          L("M0 -178V-189", ink, 3),
      ) +
      G(
        702,
        228,
        1,
        D(0, -13, 46, ink) +
          B(-46, -16, 92, 90, ink) +
          R(5, (k) => B(k * 16 - 35, -9, 6, 17, glow)),
      );
  if (i === 50)
    out +=
      R(15, (k) => {
        let h = r() * 47 + 21;
        return G(
          340 + 45 * k,
          304,
          1,
          B(0, -h, 52, h, W) +
            B(37, -h, 15, h, glow) +
            B(8, -h + 8, 15, 20, ink),
        );
      }) +
      G(
        784,
        295,
        1,
        B(-67, -119, 134, 120, W) +
          D(0, -120, 67, ink) +
          B(-67, -121, 134, 16, W) +
          B(-13, -71, 26, 71, ink) +
          D(0, -70, 13, ink) +
          L("M0 -212V-180M-9 -201H9", W, 4) +
          arch(-99, -63, 0.56, W),
      );
  if (i === 51 || i === 68)
    out +=
      R(10, (k) => arch(k * 111, 396, 1.1, ink)) +
      B(0, 217, 1000, 25, ink) +
      B(0, 219, 1000, 2, glow) +
      G(
        806,
        219,
        1,
        B(-373, -33, 373, 32, ink) +
          P("M0 0V-30L36 -18L45 0Z", ink) +
          R(25, (k) => B(k * 15 - 365, -27, 8, 11, glow)) +
          P("M31 -11L205 -60L191 18Z", glow, 0.34) +
          bulb(33, -11, 0.7) +
          (i === 68
            ? B(-2, -51, 12, 32, ink) +
              R(14, (k) => D(-11 - k * 18, -59 - k * 4, r() * 21 + 11, H, 0.63))
            : ""),
      );
  if (i === 52)
    out += G(
      739,
      115,
      1,
      oval(0, 0, 158, 56, W) +
        P("M-146 -19L-193 -56L-177 0L-189 52L-127 26Z", ink) +
        oval(0, 8, 156, 32, glow) +
        oval(0, 18, 149, 11, mid) +
        P("M-41 51L-28 79H45L70 48Z", ink) +
        R(5, (k) => B(k * 13 - 23, 60, 8, 9, glow)),
      -12,
    );
  if (i === 53)
    out += G(
      729,
      264,
      1,
      L("M-248 40Q0 -133 245 40", ink, 19) +
        L("M-208 -11Q0 -149 214 -11", ink, 5) +
        R(29, (k) =>
          B(k * 14 - 196, -85 + Math.pow((k - 14) / 14, 2) * 65, 3, 44, ink),
        ) +
        R(3, (k) => tree(-179 + k * 214, 51, k === 1 ? 0.4 : 1.75, ink)),
    );
  if (i === 66)
    out += G(
      762,
      167,
      1,
      P("M-139 0L-55 99L-24 86L3 153L49 77L64 88L127 0Z", ink) +
        P("M-139 0L3 153L-30 47L91 0", far) +
        oval(-6, 1, 133, 19, "#529395") +
        house(21, -12, 0.87, far) +
        tree(-71, -6, 1.32, ink) +
        tree(-41, -4, 0.71, ink) +
        R(8, (k) => B(48 + 3 * k, 0, 3, 223 - k * 12, "url(#aurora)")),
    );
  if (i === 67)
    out += G(
      733,
      316,
      1,
      D(0, -120, 207, H, 0.64) +
        D(0, -120, 113, ink) +
        L("M-118 -120a118 118 0 1 0 236 0a118 118 0 1 0 -236 0", W, 6) +
        D(-12, -134, 77, A) +
        R(60, () => {
          let a = r() * tau,
            b = r() * 104;
          return star(Math.sin(a) * b, -120 + Math.cos(a) * b, r() * 0.37);
        }) +
        star(-81, -206, 2.4),
    );
  if (i === 69)
    out +=
      R(11, (k) =>
        G(
          530 + 38 * k,
          264,
          0.41 + Math.sin((k / 10) * Math.PI) * r(),
          B(-19, -121, 38, 172, far) +
            P("M-23 -117L0 -204L23 -117", W) +
            B(-6, -98, 12, 23, glow),
        ),
      ) +
      R(34, () =>
        oval(92 + r() * 900, 222 + r() * 85, r() * 111 + 47, r() * 33 + 18, A),
      );
  if (i === 70)
    out +=
      G(
        796,
        300,
        1,
        D(0, -66, 82, ink) +
          B(-88, -70, 176, 82, ink) +
          B(-98, -69, 196, 7, far) +
          G(
            -14,
            -103,
            1,
            B(-10, -107, 26, 101, ink) +
              B(-17, -104, 40, 9, far) +
              B(-17, -112, 40, 6, glow),
            -37,
          ) +
          L("M-68 -89Q-44 -164 29 -136", glow, 2) +
          R(9, (k) => B(-70 + k * 16, -44, 7, 14, glow)),
      ) + stars;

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
  if (sea) out += surface(x);
  if (i !== 23) out += ridge(sea ? 405 : i >= 36 ? 382 : 346, 72, ink, 0.9, 3);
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
  if (i === 49)
    out += G(
      710,
      352,
      0.93,
      P("M-161 -48Q-119 -12 -9 -20T154 -51Q105 25 -109 -1Z", ink) +
        L("M-115 -10L-83 -103", ink, 5) +
        D(-90, -76, 8, ink) +
        P("M-97 -73L-85 -75L-62 -14H-108Z", ink),
    );
  if (i === 54)
    out += R(19, (k) => {
      let a = 100 + r() * 885,
        b = 326 + r() * 95;
      return (
        oval(a, b, 13 + r() * 75, 8, ink, 0.87) +
        G(
          a,
          b,
          0.3 + r() * 0.72,
          R(7, (j) =>
            G(
              0,
              0,
              1,
              P("M0 0Q-25 -20 0 -55Q23 -23 0 0", j % 2 ? "#ef89b5" : W, 0.88),
              j * 27 - 80,
            ),
          ) + D(0, -8, 20, H),
        )
      );
    });
  if (i === 55)
    out += R(19, (k) => {
      let a = 630 + k * 9,
        b = k * 87 - 340;
      return (
        P("M" + a + " 265L" + b + " 422h74Z", k % 2 ? "#a361dd" : "#633a94") +
        R(33, (j) => {
          let u = r();
          return D(
            a + (b + 36 - a) * u + (r() - 0.5) * 68 * u,
            265 + u * 155,
            u * 4,
            "#ffe4fe",
            0.57,
          );
        })
      );
    });
  if (i === 56 || i === 59)
    out += R(20, (k) => {
      let a = k * 56,
        b = 141 + r() * 222,
        s = 0.7 + b / 340;
      return (
        L("M" + a + " 430Q" + (a + 20) + " 303 " + a + " " + b, ink, 8) +
        G(
          a,
          b,
          s,
          i === 59
            ? flower(0, 0, 1.42, "#ffc33e", 17) + D(0, 0, 20, ink)
            : R(6, (j) =>
                G(
                  0,
                  0,
                  1 - j * 0.135,
                  P(
                    "M-38 0Q-34 -58 8 -33Q58 -44 30 16Q-24 67 -38 0",
                    j % 2 ? "#eb5d7e" : "#ff9b94",
                  ),
                  j * 59,
                ),
              ) + D(0, 0, 7, far),
          r() * 45,
        )
      );
    });
  if (i === 57)
    out += R(11, (k) =>
      G(
        263 + r() * 670,
        56 + r() * 272,
        k === 10 ? 1.32 : 0.17 + r() * 0.66,
        D(0, 0, 129, H, 0.58) +
          R(
            2,
            (j) =>
              '<g transform="scale(' +
              (j ? -1 : 1) +
              ' 1)">' +
              P(
                "M0 0Q-62 -102 -62 -45Q-61 -14 -23 -6Q-75 29 -41 39Q-12 52 0 0",
                glow,
              ) +
              P("M-4 -1Q-53 -70 -55 -48Q-57 -21 -4 -1", mid) +
              L("M0 0Q0 -18 -14 -24", ink, 2) +
              "</g>",
          ),
        r() * 89 - 43,
      ),
    );
  if (i === 58)
    out += R(14, (k) =>
      G(
        k * 78,
        439,
        0.85 + r() * 0.6,
        B(0, -590, 14, 590, k % 2 ? far : ink) +
          R(6, (j) =>
            G(
              0,
              -69 * j,
              1,
              B(-2, -3, 19, 3, glow, 0.33) +
                P(
                  "M0 0Q-11 -64 -91 -68Q-53 -58 0 0Q47 -72 110 -54Q77 -36 0 0",
                  ink,
                ),
              r() * 48 - 24,
            ),
          ),
        r() * 30 - 15,
      ),
    );
  if (i >= 60 && i <= 65) {
    out += B(0, 0, 1000, 420, top) + D(726, 200, 344, H, 0.66) + stars;
    if (i === 60)
      out +=
        P("M733 50L575 326H891Z", mid) +
        P("M733 59L581 321H883Z", ink) +
        P("M733 59L751 296L581 321Z", far) +
        L("M733 50L575 326H891ZM581 321L751 296L883 321M733 59L751 296", W, 2) +
        L("M0 355L653 189L795 166", W, 4) +
        R(6, (k) =>
          G(
            795,
            166,
            1,
            B(
              0,
              -5,
              290,
              13,
              [
                "#fd6486",
                "#ff9358",
                "#fff576",
                "#7cffa9",
                "#47ddff",
                "#c774ff",
              ][k],
            ),
            k * 5 - 17,
          ),
        ) +
        star(793, 166, 2);
    if ([61, 62, 65].includes(i))
      out +=
        R(6, (k) =>
          G(
            0,
            k * 36,
            1,
            R(17, (j) =>
              L(
                "M-15 " +
                  (203 + j * 5) +
                  "Q350 " +
                  (-280 + k * 81) +
                  " 610 " +
                  (157 + j * 5) +
                  "T1040 " +
                  (67 + j * 8),
                j % 4 ? glow : W,
                0.7 + j * 0.09,
                0.16 + j * 0.021,
              ),
            ),
            (i - 62) * 3,
          ),
        ) +
        D(773, 171, 67, S) +
        D(764, 155, 64, top, 0.8);
    if (i === 63)
      out += G(
        738,
        216,
        1,
        D(0, 0, 183, ink) +
          R(38, (k) =>
            L(
              "M" +
                (66 + k * 3) +
                " 0a" +
                (66 + k * 3) +
                " " +
                (66 + k * 3) +
                " 0 1 1 -0.01 -1",
              k % 5 ? mid : glow,
              1,
              0.43,
            ),
          ) +
          P(
            "M0 0L-157 -94Q-118 -161 -73 -167ZM0 0L157 94Q118 161 73 167Z",
            W,
            0.19,
          ) +
          D(0, 0, 67, S) +
          D(0, 0, 11, ink) +
          L("M245 -183L201 12L115 86", glow, 12) +
          G(127, 75, 1, B(-23, -10, 46, 22, W), -37),
      );
    if (i === 64)
      out += G(
        729,
        212,
        1,
        R(24, (k) =>
          G(
            0,
            0,
            1,
            P(
              "M0 0L-21 -114L0 -206L21 -114Z",
              [glow, mid, "#70badc", "#fbafa2"][k % 4],
            ) +
              P("M0 -206L0 -60L19 -114Z", ink, 0.33) +
              L("M0 -206L-21 -114L0 0L21 -114Z", ink, 3),
            k * 15,
          ),
        ) +
          flower(0, 0, 2.4, W, 12) +
          D(0, 0, 24, glow),
      );
  }
  if (i === 68)
    out += R(8, (k) => D(826 - k * 34, 155 - r() * 48, r() * 47 + 23, A, 0.35));
  if (i === 71)
    out +=
      P(
        "M-10 325Q343 430 618 202Q858 -30 948 186Q852 101 813 259Q754 381 1060 338V430H0Z",
        far,
      ) +
      R(15, (k) =>
        L(
          "M-5 " +
            (310 + k * 10) +
            "Q347 449 635 " +
            (175 + k * 7) +
            "Q847 " +
            (1 + k * 7) +
            " 927 170",
          k % 3 ? glow : W,
          2 + r() * 3,
          0.68,
        ),
      ) +
      R(86, (k) => {
        let u = r();
        return D(
          595 + 344 * u,
          185 - 107 * Math.sin(Math.PI * u) + (r() - 0.5) * 52,
          r() * 8 + 1,
          W,
          0.84,
        );
      });
  out +=
    B(0, 318, 1000, 102, Z, 0.45) +
    oval(157, 50, 383, 193, H, 0.11) +
    R(30, () => {
      let a = r() * 1000,
        b = 310 + r() * 109;
      return D(a, b, r() * 13, A, 0.24) + D(a, b, r() * 2, glow, 0.63);
    });

  return (out + "</svg>").replace(/(\d+\.\d{2})\d+/g, "$1");
}
const dir = root + "public/landscapes/";
await mkdir(dir,{recursive:true});
await copyFile(existsSync(root+"LiveAudience.svg") ? root+"LiveAudience.svg" : root+"../ios/Sources/Assets.xcassets/LiveAudience.imageset/LiveAudience.svg",dir+"live.svg");
await mkdir(dir, { recursive: true });
const tiles = [];
for (let i = 0; i < names.length; i++) {
  const input = Buffer.from(landscape(i));
  await writeFile(dir + i + ".svg", input);
  tiles.push({ input, top: Math.floor(i / 6) * 420, left: (i % 6) * 1000 });
}
if (process.argv.includes("--ios")) {
  const { default: sharp } = await import("sharp");
  for (let n = process.argv.includes("--eclipse") ? 4 : process.argv.includes("--aura") ? 2 : 0; n < names.length / 36; n++) {
    const layer = tiles
      .slice(n * 36, n * 36 + 36)
      .map((t) => ({ ...t, top: t.top % 2520 }));
    const file = root + "../ios/Sources/Landscapes" + (n || "") + ".jpg";
    await sharp({
      create: { width: 6000, height: Math.ceil(layer.length/6)*420, channels: 3, background: "#050d24" },
    })
      .composite(layer)
      .jpeg({ quality: 92, chromaSubsampling: "4:4:4" })
      .toFile(file);
    await sharp(file)
      .resize(1440)
      .jpeg({ quality: 90 })
      .toFile(root + "../../docs/iphone/galerie" + (n || "") + ".jpg");
  }
  await writeFile(
    root + "../ios/Sources/Scenery.swift",
    "// Généré par apps/web/landscapes.mjs --ios\nenum Scenery {\n    static let names = " +
      JSON.stringify(names, null, 4) +
      "\n}\n",
  );
}
