/// Describes a curated tricky English spelling/pronunciation pattern backed by
/// a SQL `WHERE` clause against the `chunks` table in `words.db`.
class PhonicsPattern {
  const PhonicsPattern({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.exampleWord,
    required this.whereClause,
  });

  final String id;
  final String title;
  final String subtitle;
  final String badge;
  final String exampleWord;
  final String whereClause;
}

/// Curated list of tricky phonics patterns verified against `words.db`.
const List<PhonicsPattern> kPhonicsPatterns = [
  PhonicsPattern(
    id: 'silent_k',
    title: 'Silent K',
    subtitle: 'K is silent before N',
    badge: 'kn',
    exampleWord: 'know',
    whereClause:
        "chunks.display LIKE '%[k]%' AND LOWER(chunks.written) LIKE 'kn%'",
  ),
  PhonicsPattern(
    id: 'silent_w',
    title: 'Silent W',
    subtitle: 'W is silent in WR and some WH words',
    badge: 'wr',
    exampleWord: 'wrong',
    whereClause:
        "chunks.display LIKE '%[w]%' AND (LOWER(chunks.written) LIKE 'wr%' OR LOWER(chunks.written) LIKE 'wh%')",
  ),
  PhonicsPattern(
    id: 'silent_gh',
    title: 'Silent GH',
    subtitle: 'GH is often completely silent',
    badge: 'gh',
    exampleWord: 'night',
    whereClause: "chunks.display LIKE '%[gh]%'",
  ),
  PhonicsPattern(
    id: 'silent_b',
    title: 'Silent B',
    subtitle: 'B is silent in words like doubt and debt',
    badge: 'bt',
    exampleWord: 'doubt',
    whereClause: "chunks.display LIKE '%[b]%' AND chunks.is_tricky = 1",
  ),
  PhonicsPattern(
    id: 'silent_e',
    title: 'Silent Final E',
    subtitle: 'Final E is not spoken',
    badge: 'e',
    exampleWord: 'make',
    whereClause: "LOWER(chunks.tip) LIKE '%final e is silent%'",
  ),
  PhonicsPattern(
    id: 'ph_as_f',
    title: 'PH sounds like F',
    subtitle: 'PH makes an F sound',
    badge: 'ph',
    exampleWord: 'phone',
    whereClause: "LOWER(chunks.tip) LIKE '%p h sounds like f%'",
  ),
  PhonicsPattern(
    id: 'soft_c',
    title: 'Soft C',
    subtitle: 'C sounds like S before E, I, or Y',
    badge: 'ce',
    exampleWord: 'city',
    whereClause: "LOWER(chunks.tip) LIKE '%c sounds like s%'",
  ),
  PhonicsPattern(
    id: 'soft_g',
    title: 'Soft G',
    subtitle: 'G sounds like J',
    badge: 'ge',
    exampleWord: 'large',
    whereClause: "LOWER(chunks.tip) LIKE '%g sounds like j%'",
  ),
  PhonicsPattern(
    id: 'tion_sh',
    title: 'TION / TI as SH',
    subtitle: 'TI and TION sound like SH or SHUN',
    badge: 'ti',
    exampleWord: 'nation',
    whereClause:
        "(LOWER(chunks.tip) LIKE '%t i sounds like sh%' OR LOWER(chunks.tip) LIKE '%t i o n sounds like shun%')",
  ),
  PhonicsPattern(
    id: 's_as_z',
    title: 'S sounds like Z',
    subtitle: 'S is pronounced with a Z buzz',
    badge: 's→z',
    exampleWord: 'these',
    whereClause: "LOWER(chunks.tip) LIKE '%s sounds like z%'",
  ),
];
