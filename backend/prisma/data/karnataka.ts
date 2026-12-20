// Districts and taluks of Karnataka, with the 4-letter codes used inside
// Family / Member IDs (e.g. Bengaluru Urban / Anekal → BENG-ANEK-0001-01).
//
// NOTE: this list was compiled WITHOUT an official source (from general
// knowledge of the 31 districts and the taluks created up to 2020–2023, such as
// Vijayanagara district, Hanur, Kushalnagar, Ponnampet, Harohalli, Kalasa).
// Check it against the Karnataka Revenue Department list before relying on it,
// and correct names from Masters → Locations. Codes that already appear in
// issued Family IDs cannot be changed from the admin panel.
//
// Rules: district codes are unique; taluk codes are unique within their
// district; every code is exactly 4 capital letters. Used by prisma/seed.ts and
// scripts/upgrade-22-fields.ts (both match existing rows by name).

export interface KarnatakaDistrict {
  name: string;
  code: string;
  taluks: [name: string, code: string][];
}

export const KARNATAKA: KarnatakaDistrict[] = [
  { name: "Bagalkote", code: "BAGA", taluks: [["Bagalkote", "BAGA"], ["Badami", "BADA"], ["Bilagi", "BILA"], ["Guledgudda", "GULE"], ["Hungund", "HUNG"], ["Ilkal", "ILKA"], ["Jamkhandi", "JAMK"], ["Mudhol", "MUDH"], ["Rabkavi Banhatti", "RABK"], ["Terdal", "TERD"]] },
  { name: "Ballari", code: "BALL", taluks: [["Ballari", "BALL"], ["Kampli", "KAMP"], ["Kurugodu", "KURU"], ["Sanduru", "SAND"], ["Siruguppa", "SIRU"]] },
  {
    name: "Belagavi", code: "BELA",
    taluks: [["Athani", "ATHA"], ["Bailhongal", "BAIL"], ["Belagavi", "BELA"], ["Chikkodi", "CHIK"], ["Gokak", "GOKA"], ["Hukkeri", "HUKK"], ["Kagwad", "KAGW"], ["Khanapur", "KHAN"], ["Kittur", "KITT"], ["Mudalagi", "MUDA"], ["Nippani", "NIPP"], ["Raibag", "RAIB"], ["Ramdurg", "RAMD"], ["Saundatti", "SAUN"], ["Yaragatti", "YARA"]],
  },
  { name: "Bengaluru Rural", code: "BENR", taluks: [["Devanahalli", "DEVA"], ["Doddaballapura", "DODD"], ["Hoskote", "HOSK"], ["Nelamangala", "NELA"]] },
  { name: "Bengaluru Urban", code: "BENG", taluks: [["Anekal", "ANEK"], ["Bengaluru East", "BNGE"], ["Bengaluru North", "BNGN"], ["Bengaluru South", "BNGS"], ["Yelahanka", "YELA"]] },
  { name: "Bidar", code: "BIDA", taluks: [["Aurad", "AURA"], ["Basavakalyan", "BASA"], ["Bhalki", "BHAL"], ["Bidar", "BIDA"], ["Chitguppa", "CHIT"], ["Hulsoor", "HULS"], ["Humnabad", "HUMN"], ["Kamalnagar", "KAMA"]] },
  { name: "Chamarajanagara", code: "CHAM", taluks: [["Chamarajanagara", "CHAM"], ["Gundlupet", "GUND"], ["Hanur", "HANU"], ["Kollegala", "KOLL"], ["Yelandur", "YELA"]] },
  { name: "Chikkaballapura", code: "CKBL", taluks: [["Bagepalli", "BAGE"], ["Chikkaballapura", "CHIK"], ["Chintamani", "CHIN"], ["Gauribidanur", "GAUR"], ["Gudibande", "GUDI"], ["Sidlaghatta", "SIDL"]] },
  {
    name: "Chikkamagaluru", code: "CKMG",
    taluks: [["Ajjampura", "AJJA"], ["Chikkamagaluru", "CHIK"], ["Kadur", "KADU"], ["Kalasa", "KALA"], ["Koppa", "KOPP"], ["Mudigere", "MUDI"], ["Narasimharajapura", "NARA"], ["Sringeri", "SRIN"], ["Tarikere", "TARI"]],
  },
  { name: "Chitradurga", code: "CHIT", taluks: [["Challakere", "CHAL"], ["Chitradurga", "CHIT"], ["Hiriyur", "HIRI"], ["Holalkere", "HOLA"], ["Hosadurga", "HOSA"], ["Molakalmuru", "MOLA"]] },
  {
    name: "Dakshina Kannada", code: "DAKS",
    taluks: [["Bantwal", "BANT"], ["Belthangady", "BELT"], ["Kadaba", "KADA"], ["Mangaluru", "MANG"], ["Moodabidri", "MOOD"], ["Mulki", "MULK"], ["Puttur", "PUTT"], ["Sullia", "SULL"], ["Ullal", "ULLA"]],
  },
  { name: "Davanagere", code: "DAVA", taluks: [["Channagiri", "CHAN"], ["Davanagere", "DAVA"], ["Harihar", "HARI"], ["Honnali", "HONN"], ["Jagalur", "JAGA"], ["Nyamathi", "NYAM"]] },
  { name: "Dharwad", code: "DHAR", taluks: [["Alnavar", "ALNA"], ["Annigeri", "ANNI"], ["Dharwad", "DHAR"], ["Hubballi", "HUBB"], ["Hubballi Urban", "HUBU"], ["Kalghatgi", "KALG"], ["Kundgol", "KUND"], ["Navalgund", "NAVA"]] },
  { name: "Gadag", code: "GADA", taluks: [["Gadag", "GADA"], ["Gajendragad", "GAJE"], ["Lakshmeshwar", "LAKS"], ["Mundargi", "MUND"], ["Nargund", "NARG"], ["Ron", "RONN"], ["Shirahatti", "SHIR"]] },
  {
    name: "Hassan", code: "HASS",
    taluks: [["Alur", "ALUR"], ["Arakalagudu", "ARAK"], ["Arsikere", "ARSI"], ["Belur", "BELU"], ["Channarayapatna", "CHAN"], ["Hassan", "HASS"], ["Holenarasipura", "HOLE"], ["Sakleshpura", "SAKL"]],
  },
  { name: "Haveri", code: "HAVE", taluks: [["Byadgi", "BYAD"], ["Hangal", "HANG"], ["Haveri", "HAVE"], ["Hirekerur", "HIRE"], ["Ranebennur", "RANE"], ["Rattihalli", "RATT"], ["Savanur", "SAVA"], ["Shiggaon", "SHIG"]] },
  {
    name: "Kalaburagi", code: "KALA",
    taluks: [["Afzalpur", "AFZA"], ["Aland", "ALAN"], ["Chincholi", "CHIN"], ["Chittapur", "CHIT"], ["Jevargi", "JEVA"], ["Kalaburagi", "KALA"], ["Kalagi", "KALG"], ["Kamalapur", "KAMA"], ["Sedam", "SEDA"], ["Shahabad", "SHAH"], ["Yadrami", "YADR"]],
  },
  { name: "Kodagu", code: "KODA", taluks: [["Kushalnagar", "KUSH"], ["Madikeri", "MADI"], ["Ponnampet", "PONN"], ["Somwarpet", "SOMW"], ["Virajpet", "VIRA"]] },
  { name: "Kolar", code: "KOLA", taluks: [["Bangarapet", "BANG"], ["Kolar", "KOLA"], ["Kolar Gold Fields (KGF)", "KGFL"], ["Malur", "MALU"], ["Mulbagal", "MULB"], ["Srinivaspur", "SRIN"]] },
  { name: "Koppal", code: "KOPP", taluks: [["Gangavathi", "GANG"], ["Kanakagiri", "KANA"], ["Karatagi", "KARA"], ["Koppal", "KOPP"], ["Kukanoor", "KUKA"], ["Kushtagi", "KUSH"], ["Yelburga", "YELB"]] },
  { name: "Mandya", code: "MAND", taluks: [["K.R. Pete", "KRPE"], ["Maddur", "MADD"], ["Malavalli", "MALA"], ["Mandya", "MAND"], ["Nagamangala", "NAGA"], ["Pandavapura", "PAND"], ["Srirangapatna", "SRIR"]] },
  {
    name: "Mysuru", code: "MYSU",
    taluks: [["H.D. Kote", "HDKO"], ["Hunsur", "HUNS"], ["K.R. Nagar", "KRNA"], ["Mysuru", "MYSU"], ["Nanjangud", "NANJ"], ["Periyapatna", "PERI"], ["Saligrama", "SALI"], ["Saragur", "SARA"], ["T. Narasipura", "TNAR"]],
  },
  { name: "Raichur", code: "RAIC", taluks: [["Devadurga", "DEVA"], ["Lingsugur", "LING"], ["Manvi", "MANV"], ["Maski", "MASK"], ["Raichur", "RAIC"], ["Sindhanur", "SIND"], ["Sirwar", "SIRW"]] },
  // Renamed "Bengaluru South" district in 2025; kept under its long-used name.
  { name: "Ramanagara", code: "RAMA", taluks: [["Channapatna", "CHAN"], ["Harohalli", "HARO"], ["Kanakapura", "KANA"], ["Magadi", "MAGA"], ["Ramanagara", "RAMA"]] },
  { name: "Shivamogga", code: "SHIV", taluks: [["Bhadravati", "BHAD"], ["Hosanagara", "HOSA"], ["Sagar", "SAGA"], ["Shikaripura", "SHIK"], ["Shivamogga", "SHIV"], ["Sorab", "SORA"], ["Thirthahalli", "THIR"]] },
  {
    name: "Tumakuru", code: "TUMA",
    taluks: [["Chikkanayakanahalli", "CHIK"], ["Gubbi", "GUBB"], ["Koratagere", "KORA"], ["Kunigal", "KUNI"], ["Madhugiri", "MADH"], ["Pavagada", "PAVA"], ["Sira", "SIRA"], ["Tiptur", "TIPT"], ["Tumakuru", "TUMA"], ["Turuvekere", "TURU"]],
  },
  { name: "Udupi", code: "UDUP", taluks: [["Brahmavar", "BRAH"], ["Byndoor", "BYND"], ["Hebri", "HEBR"], ["Kapu", "KAPU"], ["Karkala", "KARK"], ["Kundapura", "KUND"], ["Udupi", "UDUP"]] },
  {
    name: "Uttara Kannada", code: "UTTA",
    taluks: [["Ankola", "ANKO"], ["Bhatkal", "BHAT"], ["Dandeli", "DAND"], ["Haliyal", "HALI"], ["Honnavar", "HONN"], ["Joida", "JOID"], ["Karwar", "KARW"], ["Kumta", "KUMT"], ["Mundgod", "MUND"], ["Siddapur", "SIDD"], ["Sirsi", "SIRS"], ["Yellapur", "YELL"]],
  },
  {
    name: "Vijayanagara", code: "VIJN",
    taluks: [["Hagaribommanahalli", "HAGA"], ["Harapanahalli", "HARA"], ["Hoovina Hadagali", "HOOV"], ["Hosapete", "HOSP"], ["Kotturu", "KOTT"], ["Kudligi", "KUDL"]],
  },
  {
    name: "Vijayapura", code: "VIJP",
    taluks: [["Alamel", "ALAM"], ["Babaleshwar", "BABA"], ["Basavana Bagewadi", "BASA"], ["Chadachan", "CHAD"], ["Devara Hippargi", "DEVA"], ["Indi", "INDI"], ["Kolhar", "KOLH"], ["Muddebihal", "MUDD"], ["Nidagundi", "NIDA"], ["Sindagi", "SIND"], ["Talikoti", "TALI"], ["Tikota", "TIKO"], ["Vijayapura", "VIJA"]],
  },
  { name: "Yadgir", code: "YADG", taluks: [["Gurmitkal", "GURM"], ["Hunasagi", "HUNA"], ["Shahapur", "SHAH"], ["Shorapur", "SHOR"], ["Vadagera", "VADA"], ["Yadgir", "YADG"]] },
];

// Throws if the list breaks its own rules (run by seed and upgrade).
export function checkKarnataka(list = KARNATAKA) {
  const codes = new Set<string>();
  for (const d of list) {
    if (!/^[A-Z]{4}$/.test(d.code) || codes.has(d.code)) throw new Error(`Bad or duplicate district code ${d.code}`);
    codes.add(d.code);
    const t = new Set<string>();
    const n = new Set<string>();
    for (const [name, code] of d.taluks) {
      if (!/^[A-Z]{4}$/.test(code) || t.has(code)) throw new Error(`Bad or duplicate taluk code ${d.code}/${code}`);
      if (n.has(name.toLowerCase())) throw new Error(`Duplicate taluk ${d.name}/${name}`);
      t.add(code);
      n.add(name.toLowerCase());
    }
  }
  return { districts: list.length, taluks: list.reduce((s, d) => s + d.taluks.length, 0) };
}
