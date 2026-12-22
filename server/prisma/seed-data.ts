// Reference data for prisma/seed.ts.

export const OPTIONS: Record<string, [code: string, label: string][]> = {
  GENDER: [['MALE', 'Male'], ['FEMALE', 'Female'], ['OTHER', 'Other']],
  CASTE: [['CHANNA_DASAR', 'Channa Dasar'], ['BOLEYA_DASAR', 'Holeya Dasar'], ['MALA_DASARI', 'Mala Dasari'], ['HOLEYA_DASARI', 'Holeya Dasari']],
  EDUCATION: [
    ['NONE', 'No formal education'], ['PRIMARY', 'Primary school'], ['HIGH_SCHOOL', 'High school (SSLC)'], ['PUC', 'Pre-university (PUC)'],
    ['DIPLOMA', 'Diploma / ITI'], ['GRADUATE', 'Graduate'], ['POST_GRADUATE', 'Post-graduate'], ['DOCTORATE', 'Doctorate'], ['OTHER', 'Other'],
  ],
  OCCUPATION: [['GOVT', 'Govt'], ['PUBLIC_SECTOR', 'Public Sector'], ['PRIVATE_SECTOR', 'Private Sector'], ['AGRICULTURIST', 'Agriculturist'], ['RETIRED', 'Retired'], ['OTHERS', 'Others']],
  MARITAL_STATUS: [['MARRIED', 'Married'], ['UNMARRIED', 'Unmarried']],
  RELATIONSHIP: [
    ['SELF', 'Self (head)'], ['SPOUSE', 'Spouse'], ['SON', 'Son'], ['DAUGHTER', 'Daughter'], ['FATHER', 'Father'], ['MOTHER', 'Mother'],
    ['BROTHER', 'Brother'], ['SISTER', 'Sister'], ['DAUGHTER_IN_LAW', 'Daughter-in-law'], ['SON_IN_LAW', 'Son-in-law'],
    ['GRANDSON', 'Grandson'], ['GRANDDAUGHTER', 'Granddaughter'], ['OTHER', 'Other relative'],
  ],
};

// All 31 districts of Karnataka with their taluks. District codes are fixed
// here; taluk codes are derived (see talukCodes) and unique within a district.
export const DISTRICTS: { name: string; code: string; taluks: string[] }[] = [
  { name: 'Bagalkote', code: 'BAGA', taluks: ['Bagalkote', 'Badami', 'Bilagi', 'Hungund', 'Jamkhandi', 'Mudhol', 'Guledgudda', 'Ilkal', 'Rabkavi Banhatti'] },
  { name: 'Ballari', code: 'BALL', taluks: ['Ballari', 'Kurugodu', 'Kampli', 'Sandur', 'Siruguppa'] },
  { name: 'Belagavi', code: 'BELA', taluks: ['Belagavi', 'Athani', 'Bailhongal', 'Chikkodi', 'Gokak', 'Hukkeri', 'Khanapur', 'Ramdurg', 'Raibag', 'Savadatti', 'Kittur', 'Nippani', 'Kagwad', 'Mudalgi', 'Yaragatti'] },
  { name: 'Bengaluru Rural', code: 'BNGR', taluks: ['Devanahalli', 'Doddaballapur', 'Hosakote', 'Nelamangala'] },
  { name: 'Bengaluru Urban', code: 'BENG', taluks: ['Anekal', 'Bengaluru North', 'Bengaluru South', 'Bengaluru East', 'Yelahanka'] },
  { name: 'Bidar', code: 'BIDA', taluks: ['Bidar', 'Aurad', 'Basavakalyan', 'Bhalki', 'Humnabad', 'Chitguppa', 'Hulsoor', 'Kamalnagar'] },
  { name: 'Chamarajanagar', code: 'CHAM', taluks: ['Chamarajanagar', 'Gundlupet', 'Kollegal', 'Yelandur', 'Hanur'] },
  { name: 'Chikkaballapur', code: 'CKBP', taluks: ['Chikkaballapur', 'Bagepalli', 'Chintamani', 'Gauribidanur', 'Gudibanda', 'Sidlaghatta', 'Manchenahalli', 'Cheluru'] },
  { name: 'Chikkamagaluru', code: 'CKMG', taluks: ['Chikkamagaluru', 'Kadur', 'Koppa', 'Mudigere', 'Narasimharajapura', 'Sringeri', 'Tarikere', 'Ajjampura', 'Kalasa'] },
  { name: 'Chitradurga', code: 'CHIT', taluks: ['Chitradurga', 'Challakere', 'Hiriyur', 'Holalkere', 'Hosadurga', 'Molakalmuru'] },
  { name: 'Dakshina Kannada', code: 'DKAN', taluks: ['Mangaluru', 'Bantwal', 'Belthangady', 'Puttur', 'Sullia', 'Moodbidri', 'Kadaba', 'Mulki', 'Ullal'] },
  { name: 'Davanagere', code: 'DAVA', taluks: ['Davanagere', 'Channagiri', 'Harihar', 'Honnali', 'Jagalur', 'Nyamathi'] },
  { name: 'Dharwad', code: 'DHAR', taluks: ['Dharwad', 'Hubballi', 'Hubballi City', 'Kalghatgi', 'Kundgol', 'Navalgund', 'Alnavar', 'Annigeri'] },
  { name: 'Gadag', code: 'GADA', taluks: ['Gadag', 'Mundargi', 'Nargund', 'Ron', 'Shirahatti', 'Gajendragad', 'Lakshmeshwar'] },
  { name: 'Hassan', code: 'HASS', taluks: ['Hassan', 'Alur', 'Arkalgud', 'Arsikere', 'Belur', 'Channarayapatna', 'Holenarasipur', 'Sakleshpur'] },
  { name: 'Haveri', code: 'HAVE', taluks: ['Haveri', 'Byadgi', 'Hangal', 'Hirekerur', 'Ranebennur', 'Savanur', 'Shiggaon', 'Rattihalli'] },
  { name: 'Kalaburagi', code: 'KALA', taluks: ['Kalaburagi', 'Afzalpur', 'Aland', 'Chincholi', 'Chittapur', 'Jevargi', 'Sedam', 'Kalagi', 'Kamalapur', 'Shahabad', 'Yadrami'] },
  { name: 'Kodagu', code: 'KODA', taluks: ['Madikeri', 'Somwarpet', 'Virajpet', 'Kushalnagar', 'Ponnampet'] },
  { name: 'Kolar', code: 'KOLA', taluks: ['Kolar', 'Bangarapet', 'Malur', 'Mulbagal', 'Srinivaspur', 'Kolar Gold Fields'] },
  { name: 'Koppal', code: 'KOPP', taluks: ['Koppal', 'Gangavathi', 'Kushtagi', 'Yelburga', 'Karatagi', 'Kanakagiri', 'Kukanoor'] },
  { name: 'Mandya', code: 'MAND', taluks: ['Mandya', 'Krishnarajpet', 'Maddur', 'Malavalli', 'Nagamangala', 'Pandavapura', 'Srirangapatna'] },
  { name: 'Mysuru', code: 'MYSU', taluks: ['Mysuru', 'Hunsur', 'Krishnarajanagara', 'Nanjangud', 'Heggadadevanakote', 'Piriyapatna', 'Tirumakudalu Narasipura', 'Saragur', 'Saligrama'] },
  { name: 'Raichur', code: 'RAIC', taluks: ['Raichur', 'Devadurga', 'Lingasugur', 'Manvi', 'Sindhanur', 'Maski', 'Sirwar'] },
  { name: 'Ramanagara', code: 'RAMA', taluks: ['Ramanagara', 'Channapatna', 'Kanakapura', 'Magadi', 'Harohalli'] },
  { name: 'Shivamogga', code: 'SHIV', taluks: ['Shivamogga', 'Bhadravati', 'Hosanagara', 'Sagar', 'Shikaripura', 'Soraba', 'Thirthahalli'] },
  { name: 'Tumakuru', code: 'TUMA', taluks: ['Tumakuru', 'Chikkanayakanahalli', 'Gubbi', 'Koratagere', 'Kunigal', 'Madhugiri', 'Pavagada', 'Sira', 'Tiptur', 'Turuvekere'] },
  { name: 'Udupi', code: 'UDUP', taluks: ['Udupi', 'Karkala', 'Kundapura', 'Byndoor', 'Brahmavar', 'Kaup', 'Hebri'] },
  { name: 'Uttara Kannada', code: 'UKAN', taluks: ['Karwar', 'Ankola', 'Bhatkal', 'Haliyal', 'Honnavar', 'Joida', 'Kumta', 'Mundgod', 'Siddapur', 'Sirsi', 'Yellapur', 'Dandeli'] },
  { name: 'Vijayapura', code: 'VIJA', taluks: ['Vijayapura', 'Basavana Bagewadi', 'Indi', 'Muddebihal', 'Sindgi', 'Babaleshwar', 'Chadchan', 'Devara Hipparagi', 'Kolhar', 'Nidagundi', 'Talikoti', 'Tikota', 'Almel'] },
  { name: 'Vijayanagara', code: 'VIJN', taluks: ['Hosapete', 'Hagaribommanahalli', 'Hoovina Hadagali', 'Harapanahalli', 'Kudligi', 'Kotturu'] },
  { name: 'Yadgir', code: 'YADG', taluks: ['Yadgir', 'Shahapur', 'Shorapur', 'Gurmitkal', 'Vadagera', 'Hunasagi'] },
];

/** Deterministic 4-letter taluk codes, unique within the district. */
export function talukCodes(names: string[]): string[] {
  const used = new Set<string>();
  return names.map((name) => {
    const words = name.toUpperCase().replace(/[^A-Z ]/g, '').split(/\s+/).filter(Boolean);
    const letters = words.join('');
    const cands: string[] = [letters.slice(0, 4)];
    if (words.length > 1) cands.push(letters.slice(0, 3) + words[1][0], words[0].slice(0, 2) + words[1].slice(0, 2), words[0][0] + words[1].slice(0, 3));
    const cons = letters[0] + letters.slice(1).replace(/[AEIOU]/g, '');
    cands.push(cons.slice(0, 4), letters.slice(0, 3) + letters[letters.length - 1]);
    for (let i = 3; i < letters.length; i++) cands.push(letters.slice(0, 3) + letters[i]);
    for (const c of 'ABCDEFGHIJKLMNOPQRSTUVWXYZ') cands.push(letters.slice(0, 3) + c);
    const code = cands.find((c) => c.length === 4 && !used.has(c))!;
    used.add(code);
    return code;
  });
}

// GPs and villages for four taluks (realistic names; more can be added or
// imported from Settings → Locations).
export const VILLAGES: { district: string; taluk: string; gps: { name: string; villages: [string, string][] }[] }[] = [
  { district: 'BENG', taluk: 'Anekal', gps: [
    { name: 'Bannerghatta', villages: [['Bannerghatta', '560083'], ['Kalkere', '560083'], ['Ragihalli', '560083']] },
    { name: 'Haragadde', villages: [['Haragadde', '560105'], ['Chikkahagade', '560105']] },
    { name: 'Indlavadi', villages: [['Indlavadi', '562106'], ['Kodlipura', '562106']] },
    { name: 'Mayasandra', villages: [['Mayasandra', '562107'], ['Thammanayakanahalli', '562107']] },
    { name: 'Samandur', villages: [['Samandur', '562125'], ['Ballur', '562125']] },
  ] },
  { district: 'MYSU', taluk: 'Hunsur', gps: [
    { name: 'Bilikere', villages: [['Bilikere', '571103'], ['Manuganahalli', '571103'], ['Hosa Ramanahalli', '571103']] },
    { name: 'Gavadagere', villages: [['Gavadagere', '571105'], ['Chilkunda', '571105']] },
    { name: 'Hanagodu', villages: [['Hanagodu', '571105'], ['Kallahalli', '571105']] },
    { name: 'Dharmapura', villages: [['Dharmapura', '571105'], ['Hosuru', '571105']] },
  ] },
  { district: 'MAND', taluk: 'Maddur', gps: [
    { name: 'Besagarahalli', villages: [['Besagarahalli', '571428'], ['Koppa', '571425']] },
    { name: 'Bharathinagar', villages: [['Bharathinagar', '571422'], ['Chikkarasinakere', '571422']] },
    { name: 'Kestur', villages: [['Kestur', '571428'], ['Hemmanahalli', '571428']] },
    { name: 'Kokkare Bellur', villages: [['Kokkare Bellur', '571433'], ['Gurudevarahalli', '571433']] },
  ] },
  { district: 'HASS', taluk: 'Arsikere', gps: [
    { name: 'Banavara', villages: [['Banavara', '573112'], ['Kenkere', '573112']] },
    { name: 'Gandasi', villages: [['Gandasi', '573119'], ['Bageshapura', '573119']] },
    { name: 'Javagal', villages: [['Javagal', '573125'], ['Kanakatte', '573125']] },
    { name: 'Jajur', villages: [['Jajur', '573103'], ['Ramanahalli', '573103']] },
  ] },
];
