part of 'indic_reference.dart';

final class _IndicCorpus {
  const _IndicCorpus({
    required this.font,
    required this.script,
    required this.block,
    required this.virama,
    required this.ra,
    required this.front,
    required this.secondMatra,
    required this.words,
    this.nukta = '',
    this.postBases = '',
    this.extra = const <String>[],
  });

  final String font, script, virama, ra, front, secondMatra, words, nukta, postBases;
  final int block;
  final List<String> extra;

  List<String> letters(Set<IndicCategory> categories) => <String>[
    for (int code = block; code < block + 128; code++)
      if (categories.contains(indicProperties(code).$1)) String.fromCharCode(code),
  ];

  Map<String, List<String>> families() {
    final List<String> consonants = letters(const <IndicCategory>{.consonant, .ra});
    final List<String> matras = letters(const <IndicCategory>{.vowelDependent});
    final List<String> vowels = letters(const <IndicCategory>{.vowelIndependent});
    final List<String> signs = letters(const <IndicCategory>{.syllableModifier});
    final List<String> marks = <String>[...matras, ...signs, if (nukta.isNotEmpty) nukta, virama];
    final String repha = '$ra$virama', rakar = '$virama$ra';
    final List<(String, String)> pairs = <(String, String)>[
      for (final String a in consonants)
        for (final String b in consonants) (a, b),
    ];
    final List<(String, String)> fifths = _every(pairs, 5).toList();
    final List<(String, String)> thirds = _every(pairs, 3).toList();
    return <String, List<String>>{
      '01 consonants': <String>[
        for (final String c in consonants) ...<String>[
          c,
          for (final String m in marks) '$c$m',
          if (nukta.isNotEmpty) '$c$nukta$virama',
        ],
      ],
      '02 pairs': <String>[
        for (final (String a, String b) in pairs) ...<String>['$a$virama$b', '$a$virama$b$front'],
      ],
      '03 pairs with matras': <String>[
        for (final (String a, String b) in fifths)
          for (final String m in matras)
            if (m != front) '$a$virama$b$m',
      ],
      '04 repha': <String>[
        for (final String c in consonants) ...<String>[
          '$repha$c',
          for (final String m in matras) '$repha$c$m',
          '$repha$c$rakar',
        ],
        for (final (String a, String b) in thirds) '$repha$a$virama$b',
        for (final String v in vowels) '$repha$v',
      ],
      '05 post-base forms': <String>[
        for (final String c in consonants)
          for (final String follower in '$ra$postBases'.split('')) ...<String>[
            '$c$virama$follower',
            for (final String m in matras) ...<String>[
              '$c$virama$follower$m',
              if (signs.isNotEmpty) '$c$virama$follower$m${signs.first}',
            ],
          ],
        for (final (String a, String b) in thirds) '$a$rakar$virama$b',
      ],
      '06 long conjuncts': <String>[
        ..._conjuncts(consonants, 3, 400, virama: virama, firstMatra: front, secondMatra: secondMatra),
        ..._conjuncts(consonants, 4, 150, virama: virama, firstMatra: front, secondMatra: secondMatra),
      ],
      '07 joiners and nukta': _joinerRows(consonants, fifths).toList(),
      '08 independent vowels': <String>[
        for (final (int index, String v) in vowels.indexed) ...<String>[
          v,
          for (final String m in signs) '$v$m',
          '$v${matras[index % matras.length]}',
          for (final String c in consonants) '$v$virama$c',
        ],
      ],
      '09 broken syllables': <String>[
        for (final String m in marks) ...<String>[
          m,
          for (final String n in marks) '$m$n',
          '$repha$m',
          '${consonants.first}$m$m',
        ],
      ],
      '10 mixed and symbols': <String>[
        ..._range(block + 0x66, block + 0x6F),
        '।',
        '॥',
        'a ${consonants.first} b',
        'Hi ${words.trim().split(RegExp(r'\s+')).first}!',
        '${consonants[0]},${consonants[1]}',
        '${consonants[0]} ${consonants[1]} ${consonants[2]}',
        ...extra,
      ],
      '11 words': words.trim().split(RegExp(r'\s+')).toSet().toList(),
      '12 generated': _generatedRows(consonants, matras, signs, vowels),
    };
  }

  Iterable<String> _joinerRows(List<String> consonants, List<(String, String)> pairs) sync* {
    for (final (String a, String b) in pairs) {
      for (final String control in <String>[_zwj, _zwnj]) {
        yield '$a$virama$control$b';
        yield '$a$virama$control$b$front';
      }
      yield '$a$_zwj$virama$b';
      if (nukta.isNotEmpty) {
        yield '$a$nukta$virama$b';
        yield '$a$virama$b$nukta';
      }
    }
    for (final String c in consonants) {
      yield '$c$virama$_zwj';
      yield '$c$virama$_zwnj';
      yield '$ra$virama$_zwj$c';
      yield '$ra$virama$_zwnj$c';
    }
  }

  List<String> _generatedRows(List<String> consonants, List<String> matras, List<String> signs, List<String> vowels) {
    final _Generator generator = _Generator(0x5eed);
    final List<String> weighted = <String>[
      ...consonants,
      ...consonants,
      ...consonants,
      ...matras,
      ...List<String>.filled(14, virama),
      if (nukta.isNotEmpty) ...<String>[nukta, nukta],
      ...signs,
      _zwj,
      _zwnj,
      ...vowels.take(6),
    ];
    return <String>[
      ...generator.sample(weighted, 700, 6),
      ...generator.sample(<String>[..._range(block, block + 127), _zwj, _zwnj], 500, 5),
    ];
  }
}

const Map<String, _IndicCorpus> _corpora = <String, _IndicCorpus>{
  'bengali': _IndicCorpus(
    font: 'NotoSansBengali-VF.ttf',
    script: 'beng',
    block: 0x0980,
    virama: '্',
    ra: 'র',
    nukta: '়',
    front: 'ি',
    secondMatra: 'ে',
    postBases: 'যব',
    extra: <String>['ৎ', 'উৎসব', 'ক্য', 'র\u200D্য', 'ক্ব', 'র্ক', 'কো', 'কৌ', 'েক', 'কেক', 'কে', 'অকে'],
    words: _bengaliWords,
  ),
  'gujarati': _IndicCorpus(
    font: 'NotoSansGujarati-VF.ttf',
    script: 'gujr',
    block: 0x0A80,
    virama: '્',
    ra: 'ર',
    nukta: '઼',
    front: 'િ',
    secondMatra: 'ે',
    extra: <String>['ૐ', 'ઽ', 'ગુજરાતી', 'ર્ક', 'સ્ત્રી', 'ક્\u200Dષ', 'ક્\u200Cષ'],
    words: _gujaratiWords,
  ),
  'tamil': _IndicCorpus(
    font: 'NotoSansTamil-VF.ttf',
    script: 'taml',
    block: 0x0B80,
    virama: '்',
    ra: 'ர',
    front: 'ெ',
    secondMatra: 'ே',
    extra: <String>['க்ஷ', 'ஸ்ரீ', 'ஃ', 'ஔ'],
    words: _tamilWords,
  ),
  'telugu': _IndicCorpus(
    font: 'NotoSansTelugu-VF.ttf',
    script: 'telu',
    block: 0x0C00,
    virama: '్',
    ra: 'ర',
    nukta: '\u0C3C',
    front: 'ి',
    secondMatra: 'ె',
    extra: <String>['ర్క', 'ర్\u200Dక', 'న్\u200Cన', 'స్త్ర', 'క్ష'],
    words: _teluguWords,
  ),
  'kannada': _IndicCorpus(
    font: 'NotoSansKannadaUI-VF.ttf',
    script: 'knda',
    block: 0x0C80,
    virama: '್',
    ra: 'ರ',
    nukta: '\u0CBC',
    front: 'ಿ',
    secondMatra: 'ೆ',
    extra: <String>['ರ್ಕ', 'ರ್\u200Dಕ', 'ಸ್ತ್ರ', 'ಕ್ಷ', 'ಕೊ', 'ಕೋ', 'ಕೈ'],
    words: _kannadaWords,
  ),
  'malayalam': _IndicCorpus(
    font: 'NotoSansMalayalamUI-VF.ttf',
    script: 'mlym',
    block: 0x0D00,
    virama: '്',
    ra: 'ര',
    front: 'െ',
    secondMatra: 'േ',
    postBases: 'യവല',
    extra: <String>['ൺ', 'ൻ', 'ർ', 'ൽ', 'ൾ', 'ൿ', 'ന്\u200D', 'ൎക', 'ക്ര', 'ക്യ', 'ക്വ', 'ക്ല'],
    words: _malayalamWords,
  ),
};

const String _bengaliWords = '''
বাংলা তবলা বাংলাদেশ কলকাতা ঢাকা চট্টগ্রাম খুলনা রাজশাহী বরিশাল সিলেট রংপুর ময়মনসিংহ কুমিল্লা
আমি তুমি আপনি আমরা তোমরা তারা তিনি ইনি এটা ওটা সেটি কেউ সবাই কোনো কিছু এবং অথবা কিন্তু কারণ
যদি তবে তাই যদিও আবার এখন তখন কখন কোথায় এখানে সেখানে আজ কাল আগামী গতকাল সকাল দুপুর বিকেল
সন্ধ্যা রাত দিন সপ্তাহ মাস বছর সময় ঘড়ি ঘণ্টা মিনিট ঋতু গ্রীষ্ম বর্ষা শরৎ শীত বসন্ত বৃষ্টি মেঘ
আকাশ বাতাস পানি জল নদী সাগর সমুদ্র পাহাড় পর্বত মাঠ বন গাছ ফুল পাতা ফল মাটি পাথর বালি আগুন আলো
অন্ধকার সূর্য চাঁদ পৃথিবী দেশ মানুষ পরিবার বন্ধু বাবা মা ভাই বোন ছেলে মেয়ে শিশু শিক্ষক ছাত্র
বিদ্যালয় বিশ্ববিদ্যালয় পাঠশালা শ্রেণি শিক্ষা বই খাতা কলম লেখা পড়া ভাষা শব্দ অক্ষর গল্প কবিতা গান
নাচ ছবি খেলা খেলোয়াড় বল দল গ্রাম শহর বাড়ি ঘর দরজা জানালা রাস্তা সেতু বাজার দোকান বাস ট্রেন নৌকা
গাড়ি বন্দর খাবার ভাত মাছ মাংস ডাল দুধ চা কফি রুটি লবণ চিনি আম কলা কমলা সবজি আলু পেঁয়াজ মরিচ
কাজ শ্রম কৃষি কৃষক পেশা কর্ম কারখানা বিজ্ঞান গবেষণা জ্ঞান প্রযুক্তি যন্ত্র বিদ্যুৎ শক্তি স্বাস্থ্য
চিকিৎসা হাসপাতাল ঔষধ ডাক্তার সংবাদ সংবাদপত্র রাজনীতি সরকার আইন আদালত বিচার স্বাধীনতা সংস্কৃতি
পরীক্ষা প্রশ্ন উত্তর নম্বর সংখ্যা গণিত ইতিহাস ভূগোল অর্থনীতি উন্নতি উদাহরণ আনন্দ দুঃখ সুখ শান্তি
সাহায্য আশা বিশ্বাস সুন্দর ভালো খারাপ ছোট বড় নতুন পুরোনো সহজ কঠিন কাছে দূরে ভিতর বাইরে সামনে
পেছনে উপর নিচে দ্রুত ধীরে প্রথম শেষ শুরু সমাপ্তি সম্ভব সত্য সংগীত নাটক চলচ্চিত্র চিত্র উৎসব
লক্ষ্য রাষ্ট্র রাষ্ট্রপতি প্রধানমন্ত্রী জ্যোতি বিদ্যালয়ের শ্রদ্ধা প্রত্যাশা জিজ্ঞাসা স্বাক্ষর ক্ষুদ্র
প্রজ্ঞা স্মৃতি সৃষ্টি দৃষ্টি বর্ণ ছন্দ কৃষ্ণ প্রকৃতি কেন্দ্র মুদ্রা স্ত্রী সন্ধিক্ষণ ঐতিহ্য যৌথ
''';

const String _gujaratiWords = '''
ગુજરાતી ગુજરાત અમદાવાદ ગાંધીનગર વડોદરા સુરત રાજકોટ ભાવનગર જામનગર જૂનાગઢ ભુજ પોરબંદર ભરૂચ
હું તમે તું આપણે અમે તેઓ તે આ પેલું કંઈ કોઈ બધા અને અથવા પરંતુ કારણ જો તો એટલે છતાં ફરી હવે
ત્યારે ક્યારે ક્યાં અહીં ત્યાં આજે કાલે ગઈકાલ આવતીકાલ સવાર બપોર સાંજ રાત દિવસ અઠવાડિયું મહિનો
વર્ષ સમય ઘડિયાળ કલાક મિનિટ ઋતુ ઉનાળો ચોમાસું શિયાળો વસંત વરસાદ વાદળ આકાશ પવન પાણી નદી સાગર
સમુદ્ર પર્વત ડુંગર મેદાન જંગલ ઝાડ વૃક્ષ ફૂલ પાન ફળ માટી પથ્થર રેતી આગ પ્રકાશ અંધારું સૂર્ય ચંદ્ર
તારો પૃથ્વી દેશ માણસ પરિવાર મિત્ર પિતા માતા ભાઈ બહેન દીકરો દીકરી બાળક શિક્ષક વિદ્યાર્થી શાળા
વિદ્યાલય મહાવિદ્યાલય વર્ગ શિક્ષણ પુસ્તક કાગળ કલમ લેખન વાંચન ભાષા શબ્દ અક્ષર વાર્તા કવિતા ગીત
સંગીત નૃત્ય ચિત્ર રમત ખેલાડી દડો ટીમ ગામ શહેર ઘર બારણું બારી રસ્તો પુલ બજાર દુકાન બસ રેલગાડી
હોડી વાહન બંદર ખોરાક ભાત દાળ દૂધ ચા કૉફી રોટલી મીઠું ખાંડ કેરી કેળું નારંગી શાક બટાટા ડુંગળી મરચું
કામ શ્રમ ખેતી ખેડૂત વ્યવસાય કર્મ ઉદ્યોગ વિજ્ઞાન સંશોધન જ્ઞાન તકનીક યંત્ર વીજળી શક્તિ સ્વાસ્થ્ય
સારવાર દવાખાનું દવા તબીબ સમાચાર અખબાર રાજકારણ સરકાર કાયદો અદાલત ન્યાય સ્વતંત્રતા સંસ્કૃતિ
પરીક્ષા પ્રશ્ન ઉત્તર ગુણ સંખ્યા ગણિત ઇતિહાસ ભૂગોળ અર્થશાસ્ત્ર વિકાસ ઉદાહરણ આનંદ દુઃખ સુખ શાંતિ
મદદ આશા વિશ્વાસ સુંદર સારું ખરાબ નાનું મોટું નવું જૂનું સરળ મુશ્કેલ નજીક દૂર અંદર બહાર આગળ પાછળ
ઉપર નીચે ઝડપ ધીમે પહેલું છેલ્લું શરૂઆત અંત શક્ય સત્ય નાટક ચલચિત્ર તહેવાર લક્ષ્ય રાષ્ટ્ર પ્રમુખ
પ્રધાનમંત્રી શ્રદ્ધા કૃષ્ણ વૃદ્ધિ દૃષ્ટિ સૃષ્ટિ સ્મૃતિ પ્રકૃતિ કેન્દ્ર સ્ત્રી જન્મદિવસ અદ્ભુત
''';
