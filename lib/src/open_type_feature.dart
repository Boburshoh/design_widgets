/// An OpenType feature, by its tag in capitals (`SS01`, `KERN`): a font's feature turned on or off by a `TypeDetails`
/// property or its `moreFeatures`, or one a font file lists. The numbers, positions, fractions and small capitals set
/// apart are `TypeDetails.numberStyle`, `position` and `fractions` and `DesignTypography.letterCase`.
/// Case-sensitive forms, `CASE`, is [caseSensitive].
enum OpenTypeFeature {
  /// Access all alternates, `AALT`.
  aalt('AALT'),

  /// Abbreviation, `ABRV`.
  abrv('ABRV'),

  /// Above-base mark positioning, `ABVM`.
  abvm('ABVM'),

  /// Above-base substitutions, `ABVS`.
  abvs('ABVS'),

  /// Alternative fractions, `AFRC`.
  afrc('AFRC'),

  /// Akhand, `AKHN`.
  akhn('AKHN'),

  /// Below-base forms, `BLWF`.
  blwf('BLWF'),

  /// Below-base mark positioning, `BLWM`.
  blwm('BLWM'),

  /// Below-base substitutions, `BLWS`.
  blws('BLWS'),

  /// Petite capitals from capitals, `C2PC`.
  c2pc('C2PC'),

  /// Contextual alternates, `CALT`.
  calt('CALT'),

  /// Case-sensitive forms, `CASE`.
  caseSensitive('CASE'),

  /// Glyph composition / decomposition, `CCMP`.
  ccmp('CCMP'),

  /// Conjunct form after ro, `CFAR`.
  cfar('CFAR'),

  /// Conjunct forms, `CJCT`.
  cjct('CJCT'),

  /// Contextual ligatures, `CLIG`.
  clig('CLIG'),

  /// Centered CJK punctuation, `CPCT`.
  cpct('CPCT'),

  /// Capital spacing, `CPSP`.
  cpsp('CPSP'),

  /// Contextual swash, `CSWH`.
  cswh('CSWH'),

  /// Cursive positioning, `CURS`.
  curs('CURS'),

  /// Character variant 1, `CV01`.
  cv01('CV01'),

  /// Character variant 2, `CV02`.
  cv02('CV02'),

  /// Character variant 3, `CV03`.
  cv03('CV03'),

  /// Character variant 4, `CV04`.
  cv04('CV04'),

  /// Character variant 5, `CV05`.
  cv05('CV05'),

  /// Character variant 6, `CV06`.
  cv06('CV06'),

  /// Character variant 7, `CV07`.
  cv07('CV07'),

  /// Character variant 8, `CV08`.
  cv08('CV08'),

  /// Character variant 9, `CV09`.
  cv09('CV09'),

  /// Character variant 10, `CV10`.
  cv10('CV10'),

  /// Character variant 11, `CV11`.
  cv11('CV11'),

  /// Character variant 12, `CV12`.
  cv12('CV12'),

  /// Character variant 13, `CV13`.
  cv13('CV13'),

  /// Character variant 14, `CV14`.
  cv14('CV14'),

  /// Character variant 15, `CV15`.
  cv15('CV15'),

  /// Character variant 16, `CV16`.
  cv16('CV16'),

  /// Character variant 17, `CV17`.
  cv17('CV17'),

  /// Character variant 18, `CV18`.
  cv18('CV18'),

  /// Character variant 19, `CV19`.
  cv19('CV19'),

  /// Character variant 20, `CV20`.
  cv20('CV20'),

  /// Character variant 21, `CV21`.
  cv21('CV21'),

  /// Character variant 22, `CV22`.
  cv22('CV22'),

  /// Character variant 23, `CV23`.
  cv23('CV23'),

  /// Character variant 24, `CV24`.
  cv24('CV24'),

  /// Character variant 25, `CV25`.
  cv25('CV25'),

  /// Character variant 26, `CV26`.
  cv26('CV26'),

  /// Character variant 27, `CV27`.
  cv27('CV27'),

  /// Character variant 28, `CV28`.
  cv28('CV28'),

  /// Character variant 29, `CV29`.
  cv29('CV29'),

  /// Character variant 30, `CV30`.
  cv30('CV30'),

  /// Character variant 31, `CV31`.
  cv31('CV31'),

  /// Character variant 32, `CV32`.
  cv32('CV32'),

  /// Character variant 33, `CV33`.
  cv33('CV33'),

  /// Character variant 34, `CV34`.
  cv34('CV34'),

  /// Character variant 35, `CV35`.
  cv35('CV35'),

  /// Character variant 36, `CV36`.
  cv36('CV36'),

  /// Character variant 37, `CV37`.
  cv37('CV37'),

  /// Character variant 38, `CV38`.
  cv38('CV38'),

  /// Character variant 39, `CV39`.
  cv39('CV39'),

  /// Character variant 40, `CV40`.
  cv40('CV40'),

  /// Character variant 41, `CV41`.
  cv41('CV41'),

  /// Character variant 42, `CV42`.
  cv42('CV42'),

  /// Character variant 43, `CV43`.
  cv43('CV43'),

  /// Character variant 44, `CV44`.
  cv44('CV44'),

  /// Character variant 45, `CV45`.
  cv45('CV45'),

  /// Character variant 46, `CV46`.
  cv46('CV46'),

  /// Character variant 47, `CV47`.
  cv47('CV47'),

  /// Character variant 48, `CV48`.
  cv48('CV48'),

  /// Character variant 49, `CV49`.
  cv49('CV49'),

  /// Character variant 50, `CV50`.
  cv50('CV50'),

  /// Character variant 51, `CV51`.
  cv51('CV51'),

  /// Character variant 52, `CV52`.
  cv52('CV52'),

  /// Character variant 53, `CV53`.
  cv53('CV53'),

  /// Character variant 54, `CV54`.
  cv54('CV54'),

  /// Character variant 55, `CV55`.
  cv55('CV55'),

  /// Character variant 56, `CV56`.
  cv56('CV56'),

  /// Character variant 57, `CV57`.
  cv57('CV57'),

  /// Character variant 58, `CV58`.
  cv58('CV58'),

  /// Character variant 59, `CV59`.
  cv59('CV59'),

  /// Character variant 60, `CV60`.
  cv60('CV60'),

  /// Character variant 61, `CV61`.
  cv61('CV61'),

  /// Character variant 62, `CV62`.
  cv62('CV62'),

  /// Character variant 63, `CV63`.
  cv63('CV63'),

  /// Character variant 64, `CV64`.
  cv64('CV64'),

  /// Character variant 65, `CV65`.
  cv65('CV65'),

  /// Character variant 66, `CV66`.
  cv66('CV66'),

  /// Character variant 67, `CV67`.
  cv67('CV67'),

  /// Character variant 68, `CV68`.
  cv68('CV68'),

  /// Character variant 69, `CV69`.
  cv69('CV69'),

  /// Character variant 70, `CV70`.
  cv70('CV70'),

  /// Character variant 71, `CV71`.
  cv71('CV71'),

  /// Character variant 72, `CV72`.
  cv72('CV72'),

  /// Character variant 73, `CV73`.
  cv73('CV73'),

  /// Character variant 74, `CV74`.
  cv74('CV74'),

  /// Character variant 75, `CV75`.
  cv75('CV75'),

  /// Character variant 76, `CV76`.
  cv76('CV76'),

  /// Character variant 77, `CV77`.
  cv77('CV77'),

  /// Character variant 78, `CV78`.
  cv78('CV78'),

  /// Character variant 79, `CV79`.
  cv79('CV79'),

  /// Character variant 80, `CV80`.
  cv80('CV80'),

  /// Character variant 81, `CV81`.
  cv81('CV81'),

  /// Character variant 82, `CV82`.
  cv82('CV82'),

  /// Character variant 83, `CV83`.
  cv83('CV83'),

  /// Character variant 84, `CV84`.
  cv84('CV84'),

  /// Character variant 85, `CV85`.
  cv85('CV85'),

  /// Character variant 86, `CV86`.
  cv86('CV86'),

  /// Character variant 87, `CV87`.
  cv87('CV87'),

  /// Character variant 88, `CV88`.
  cv88('CV88'),

  /// Character variant 89, `CV89`.
  cv89('CV89'),

  /// Character variant 90, `CV90`.
  cv90('CV90'),

  /// Character variant 91, `CV91`.
  cv91('CV91'),

  /// Character variant 92, `CV92`.
  cv92('CV92'),

  /// Character variant 93, `CV93`.
  cv93('CV93'),

  /// Character variant 94, `CV94`.
  cv94('CV94'),

  /// Character variant 95, `CV95`.
  cv95('CV95'),

  /// Character variant 96, `CV96`.
  cv96('CV96'),

  /// Character variant 97, `CV97`.
  cv97('CV97'),

  /// Character variant 98, `CV98`.
  cv98('CV98'),

  /// Character variant 99, `CV99`.
  cv99('CV99'),

  /// Distances, `DIST`.
  dist('DIST'),

  /// Discretionary ligatures, `DLIG`.
  dlig('DLIG'),

  /// Denominators, `DNOM`.
  dnom('DNOM'),

  /// Dotless forms, `DTLS`.
  dtls('DTLS'),

  /// Expert forms, `EXPT`.
  expt('EXPT'),

  /// Final glyph on line alternates, `FALT`.
  falt('FALT'),

  /// Terminal forms #2, `FIN2`.
  fin2('FIN2'),

  /// Terminal forms #3, `FIN3`.
  fin3('FIN3'),

  /// Terminal forms, `FINA`.
  fina('FINA'),

  /// Flattened accent forms, `FLAC`.
  flac('FLAC'),

  /// Full widths, `FWID`.
  fwid('FWID'),

  /// Half forms, `HALF`.
  half('HALF'),

  /// Halant forms, `HALN`.
  haln('HALN'),

  /// Alternate half widths, `HALT`.
  halt('HALT'),

  /// Historical forms, `HIST`.
  hist('HIST'),

  /// Horizontal kana alternates, `HKNA`.
  hkna('HKNA'),

  /// Historical ligatures, `HLIG`.
  hlig('HLIG'),

  /// Hangul, `HNGL`.
  hngl('HNGL'),

  /// Hojo kanji forms, `HOJO`.
  hojo('HOJO'),

  /// Half widths, `HWID`.
  hwid('HWID'),

  /// Initial forms, `INIT`.
  init('INIT'),

  /// Isolated forms, `ISOL`.
  isol('ISOL'),

  /// Italics, `ITAL`.
  ital('ITAL'),

  /// JIS2004 forms, `JP04`.
  jp04('JP04'),

  /// JIS78 forms, `JP78`.
  jp78('JP78'),

  /// JIS83 forms, `JP83`.
  jp83('JP83'),

  /// JIS90 forms, `JP90`.
  jp90('JP90'),

  /// Justification, `JUST`.
  just('JUST'),

  /// Kerning, `KERN`.
  kern('KERN'),

  /// Left bounds, `LFBD`.
  lfbd('LFBD'),

  /// Standard ligatures, `LIGA`.
  liga('LIGA'),

  /// Leading jamo forms, `LJMO`.
  ljmo('LJMO'),

  /// Localized forms, `LOCL`.
  locl('LOCL'),

  /// Left-to-right alternates, `LTRA`.
  ltra('LTRA'),

  /// Left-to-right mirrored forms, `LTRM`.
  ltrm('LTRM'),

  /// Mark positioning, `MARK`.
  mark('MARK'),

  /// Medial forms #2, `MED2`.
  med2('MED2'),

  /// Medial forms, `MEDI`.
  medi('MEDI'),

  /// Mathematical Greek, `MGRK`.
  mgrk('MGRK'),

  /// Mark to mark positioning, `MKMK`.
  mkmk('MKMK'),

  /// Alternate annotation forms, `NALT`.
  nalt('NALT'),

  /// NLC kanji forms, `NLCK`.
  nlck('NLCK'),

  /// Nukta forms, `NUKT`.
  nukt('NUKT'),

  /// Numerators, `NUMR`.
  numr('NUMR'),

  /// Optical bounds, `OPBD`.
  opbd('OPBD'),

  /// Ordinals, `ORDN`.
  ordn('ORDN'),

  /// Ornaments, `ORNM`.
  ornm('ORNM'),

  /// Proportional alternate widths, `PALT`.
  palt('PALT'),

  /// Petite capitals, `PCAP`.
  pcap('PCAP'),

  /// Proportional kana, `PKNA`.
  pkna('PKNA'),

  /// Pre-base forms, `PREF`.
  pref('PREF'),

  /// Pre-base substitutions, `PRES`.
  pres('PRES'),

  /// Post-base forms, `PSTF`.
  pstf('PSTF'),

  /// Post-base substitutions, `PSTS`.
  psts('PSTS'),

  /// Proportional widths, `PWID`.
  pwid('PWID'),

  /// Quarter widths, `QWID`.
  qwid('QWID'),

  /// Randomize, `RAND`.
  rand('RAND'),

  /// Required contextual alternates, `RCLT`.
  rclt('RCLT'),

  /// Rakar forms, `RKRF`.
  rkrf('RKRF'),

  /// Required ligatures, `RLIG`.
  rlig('RLIG'),

  /// Reph form, `RPHF`.
  rphf('RPHF'),

  /// Right bounds, `RTBD`.
  rtbd('RTBD'),

  /// Right-to-left alternates, `RTLA`.
  rtla('RTLA'),

  /// Right-to-left mirrored forms, `RTLM`.
  rtlm('RTLM'),

  /// Ruby notation forms, `RUBY`.
  ruby('RUBY'),

  /// Required variation alternates, `RVRN`.
  rvrn('RVRN'),

  /// Stylistic alternates, `SALT`.
  salt('SALT'),

  /// Scientific inferiors, `SINF`.
  sinf('SINF'),

  /// Optical size, `SIZE`.
  size('SIZE'),

  /// Simplified forms, `SMPL`.
  smpl('SMPL'),

  /// Stylistic set 1, `SS01`.
  ss01('SS01'),

  /// Stylistic set 2, `SS02`.
  ss02('SS02'),

  /// Stylistic set 3, `SS03`.
  ss03('SS03'),

  /// Stylistic set 4, `SS04`.
  ss04('SS04'),

  /// Stylistic set 5, `SS05`.
  ss05('SS05'),

  /// Stylistic set 6, `SS06`.
  ss06('SS06'),

  /// Stylistic set 7, `SS07`.
  ss07('SS07'),

  /// Stylistic set 8, `SS08`.
  ss08('SS08'),

  /// Stylistic set 9, `SS09`.
  ss09('SS09'),

  /// Stylistic set 10, `SS10`.
  ss10('SS10'),

  /// Stylistic set 11, `SS11`.
  ss11('SS11'),

  /// Stylistic set 12, `SS12`.
  ss12('SS12'),

  /// Stylistic set 13, `SS13`.
  ss13('SS13'),

  /// Stylistic set 14, `SS14`.
  ss14('SS14'),

  /// Stylistic set 15, `SS15`.
  ss15('SS15'),

  /// Stylistic set 16, `SS16`.
  ss16('SS16'),

  /// Stylistic set 17, `SS17`.
  ss17('SS17'),

  /// Stylistic set 18, `SS18`.
  ss18('SS18'),

  /// Stylistic set 19, `SS19`.
  ss19('SS19'),

  /// Stylistic set 20, `SS20`.
  ss20('SS20'),

  /// Math script style alternates, `SSTY`.
  ssty('SSTY'),

  /// Stretching glyph decomposition, `STCH`.
  stch('STCH'),

  /// Swash, `SWSH`.
  swsh('SWSH'),

  /// Titling, `TITL`.
  titl('TITL'),

  /// Trailing jamo forms, `TJMO`.
  tjmo('TJMO'),

  /// Traditional name forms, `TNAM`.
  tnam('TNAM'),

  /// Traditional forms, `TRAD`.
  trad('TRAD'),

  /// Third widths, `TWID`.
  twid('TWID'),

  /// Unicase, `UNIC`.
  unic('UNIC'),

  /// Alternate vertical metrics, `VALT`.
  valt('VALT'),

  /// Vattu variants, `VATU`.
  vatu('VATU'),

  /// Vertical alternates, `VERT`.
  vert('VERT'),

  /// Alternate vertical half metrics, `VHAL`.
  vhal('VHAL'),

  /// Vowel jamo forms, `VJMO`.
  vjmo('VJMO'),

  /// Vertical kana alternates, `VKNA`.
  vkna('VKNA'),

  /// Vertical kerning, `VKRN`.
  vkrn('VKRN'),

  /// Proportional alternate vertical metrics, `VPAL`.
  vpal('VPAL'),

  /// Vertical alternates and rotation, `VRT2`.
  vrt2('VRT2'),

  /// Vertical alternates for rotation, `VRTR`.
  vrtr('VRTR'),

  /// Slashed zero, `ZERO`.
  zero('ZERO');

  const OpenTypeFeature(this.tag);

  /// The tag in capitals: `SS01`.
  final String tag;

  /// The feature tagged [tag], in either case; null for a tag that isn't one of these.
  static OpenTypeFeature? fromTag(String tag) => _byTag[tag.toLowerCase()];

  static final Map<String, OpenTypeFeature> _byTag = Map<String, OpenTypeFeature>.unmodifiable({
    for (final OpenTypeFeature f in values) f.tag.toLowerCase(): f,
  });
}
