part of 'font_shaping.dart';

int? _canonicalPair(int starter, int following) {
  if (_canonicalCompositions[following] case (final String starters, final String composed)) {
    final int at = starters.indexOf(String.fromCharCode(starter));
    return at < 0 ? null : codePointAt(composed, at);
  }
  return _hangulPair(starter, following);
}

/// First modern Hangul leading consonant.
const int _hangulLeading = 0x1100;

/// First modern Hangul vowel.
const int _hangulVowel = 0x1161;

/// The jamo just before the first modern Hangul trailing consonant.
const int _hangulTrailing = 0x11A7;

/// First Hangul syllable in Unicode's algorithmic composition.
const int _hangulSyllable = 0xAC00;

/// The number of modern Hangul leading consonants.
const int _hangulLeadingCount = 19;

/// The number of modern Hangul vowels.
const int _hangulVowelCount = 21;

/// The number of modern Hangul trailing consonants, including no trailing consonant.
const int _hangulTrailingCount = 28;

/// The number of modern Hangul syllables, each with a consonant, a vowel and an optional trailing consonant.
const int _hangulSyllableCount = _hangulLeadingCount * _hangulVowelCount * _hangulTrailingCount;

int? _hangulPair(int starter, int following) {
  final int vowel = following - _hangulVowel;
  final int leading = starter - _hangulLeading;
  if (leading >= 0 && leading < _hangulLeadingCount && vowel >= 0 && vowel < _hangulVowelCount) {
    return _hangulSyllable + (leading * _hangulVowelCount + vowel) * _hangulTrailingCount;
  }
  final int syllable = starter - _hangulSyllable;
  final int trailing = following - _hangulTrailing;
  if (trailing > 0 &&
      trailing < _hangulTrailingCount &&
      syllable >= 0 &&
      syllable < _hangulSyllableCount &&
      syllable % _hangulTrailingCount == 0) {
    return starter + trailing;
  }
  return null;
}

/// Unicode 17.0 canonical composition pairs, omitting Full_Composition_Exclusion and algorithmic Hangul.
/// Each row keys a following scalar to aligned UTF-16 strings of starters and their compositions.
const Map<int, (String, String)> _canonicalCompositions = <int, (String, String)>{
  0x0300: (
    'AEINOUWYaeinouwy¨ÂÊÔÜâêôüĂăĒēŌōƠơƯưΑΕΗΙΟΥΩαεηιουωϊϋЕИеиἀἁἈἉἐἑἘἙἠἡἨἩἰἱἸἹὀὁὈὉὐὑὙὠὡὨὩ᾿῾',
    'ÀÈÌǸÒÙẀỲàèìǹòùẁỳ῭ẦỀỒǛầềồǜẰằḔḕṐṑỜờỪừᾺῈῊῚῸῪῺὰὲὴὶὸὺὼῒῢЀЍѐѝἂἃἊἋἒἓἚἛἢἣἪἫἲἳἺἻὂὃὊὋὒὓὛὢὣὪὫ῍῝',
  ),
  0x0301: (
    'ACEGIKLMNOPRSUWYZacegiklmnoprsuwyz¨ÂÅÆÇÊÏÔÕØÜâåæçêïôõøüĂăĒēŌōŨũƠơƯưΑΕΗΙΟΥΩαεηιουωϊϋϒГКгкἀἁἈἉἐἑἘἙἠἡἨἩἰἱἸἹὀὁὈὉὐὑὙὠὡὨὩ᾿῾',
    'ÁĆÉǴÍḰĹḾŃÓṔŔŚÚẂÝŹáćéǵíḱĺḿńóṕŕśúẃýź΅ẤǺǼḈẾḮỐṌǾǗấǻǽḉếḯốṍǿǘẮắḖḗṒṓṸṹỚớỨứΆΈΉΊΌΎΏάέήίόύώΐΰϓЃЌѓќἄἅἌἍἔἕἜἝἤἥἬἭἴἵἼἽὄὅὌὍὔὕὝὤὥὬὭ῎῞',
  ),
  0x0302: ('ACEGHIJOSUWYZaceghijosuwyzẠạẸẹỌọ', 'ÂĈÊĜĤÎĴÔŜÛŴŶẐâĉêĝĥîĵôŝûŵŷẑẬậỆệỘộ'),
  0x0303: ('AEINOUVYaeinouvyÂÊÔâêôĂăƠơƯư', 'ÃẼĨÑÕŨṼỸãẽĩñõũṽỹẪỄỖẫễỗẴẵỠỡỮữ'),
  0x0304: ('AEGIOUYaegiouyÄÆÕÖÜäæõöüǪǫȦȧȮȯΑΙΥαιυИУиуḶḷṚṛ', 'ĀĒḠĪŌŪȲāēḡīōūȳǞǢȬȪǕǟǣȭȫǖǬǭǠǡȰȱᾹῙῩᾱῑῡӢӮӣӯḸḹṜṝ'),
  0x0306: ('AEGIOUaegiouȨȩΑΙΥαιυАЕЖИУаежиуẠạ', 'ĂĔĞĬŎŬăĕğĭŏŭḜḝᾸῘῨᾰῐῠӐӖӁЙЎӑӗӂйўẶặ'),
  0x0307: (
    'ABCDEFGHIMNOPRSTWXYZabcdefghmnoprstwxyzŚśŠšſṢṣ\u{105D2}\u{105DA}',
    'ȦḂĊḊĖḞĠḢİṀṄȮṖṘṠṪẆẊẎŻȧḃċḋėḟġḣṁṅȯṗṙṡṫẇẋẏżṤṥṦṧẛṨṩ\u{105C9}\u{105E4}',
  ),
  0x0308: (
    'AEHIOUWXYaehiotuwxyÕõŪūΙΥιυϒІАЕЖЗИОУЧЫЭаежзиоучыэіӘәӨө',
    'ÄËḦÏÖÜẄẌŸäëḧïöẗüẅẍÿṎṏṺṻΪΫϊϋϔЇӒЁӜӞӤӦӰӴӸӬӓёӝӟӥӧӱӵӹӭїӚӛӪӫ',
  ),
  0x0309: ('AEIOUYaeiouyÂÊÔâêôĂăƠơƯư', 'ẢẺỈỎỦỶảẻỉỏủỷẨỂỔẩểổẲẳỞởỬử'),
  0x030A: ('AUauwy', 'ÅŮåůẘẙ'),
  0x030B: ('OUouУу', 'ŐŰőűӲӳ'),
  0x030C: ('ACDEGHIKLNORSTUZacdeghijklnorstuzÜüƷʒ', 'ǍČĎĚǦȞǏǨĽŇǑŘŠŤǓŽǎčďěǧȟǐǰǩľňǒřšťǔžǙǚǮǯ'),
  0x030F: ('AEIORUaeioruѴѵ', 'ȀȄȈȌȐȔȁȅȉȍȑȕѶѷ'),
  0x0311: ('AEIORUaeioru', 'ȂȆȊȎȒȖȃȇȋȏȓȗ'),
  0x0313: ('ΑΕΗΙΟΩαεηιορυω', 'ἈἘἨἸὈὨἀἐἠἰὀῤὐὠ'),
  0x0314: ('ΑΕΗΙΟΡΥΩαεηιορυω', 'ἉἙἩἹὉῬὙὩἁἑἡἱὁῥὑὡ'),
  0x031B: ('OUou', 'ƠƯơư'),
  0x0323: ('ABDEHIKLMNORSTUVWYZabdehiklmnorstuvwyzƠơƯư', 'ẠḄḌẸḤỊḲḶṂṆỌṚṢṬỤṾẈỴẒạḅḍẹḥịḳḷṃṇọṛṣṭụṿẉỵẓỢợỰự'),
  0x0324: ('Uu', 'Ṳṳ'),
  0x0325: ('Aa', 'Ḁḁ'),
  0x0326: ('STst', 'ȘȚșț'),
  0x0327: ('CDEGHKLNRSTcdeghklnrst', 'ÇḐȨĢḨĶĻŅŖŞŢçḑȩģḩķļņŗşţ'),
  0x0328: ('AEIOUaeiou', 'ĄĘĮǪŲąęįǫų'),
  0x032D: ('DELNTUdelntu', 'ḒḘḼṊṰṶḓḙḽṋṱṷ'),
  0x032E: ('Hh', 'Ḫḫ'),
  0x0330: ('EIUeiu', 'ḚḬṴḛḭṵ'),
  0x0331: ('BDKLNRTZbdhklnrtz', 'ḆḎḴḺṈṞṮẔḇḏẖḵḻṉṟṯẕ'),
  0x0338: ('<=>←→↔⇐⇒⇔∃∈∋∣∥∼≃≅≈≍≡≤≥≲≳≶≷≺≻≼≽⊂⊃⊆⊇⊑⊒⊢⊨⊩⊫⊲⊳⊴⊵', '≮≠≯↚↛↮⇍⇏⇎∄∉∌∤∦≁≄≇≉≭≢≰≱≴≵≸≹⊀⊁⋠⋡⊄⊅⊈⊉⋢⋣⊬⊭⊮⊯⋪⋫⋬⋭'),
  0x0342: ('¨αηιυωϊϋἀἁἈἉἠἡἨἩἰἱἸἹὐὑὙὠὡὨὩ᾿῾', '῁ᾶῆῖῦῶῗῧἆἇἎἏἦἧἮἯἶἷἾἿὖὗὟὦὧὮὯ῏῟'),
  0x0345: (
    'ΑΗΩάήαηωώἀἁἂἃἄἅἆἇἈἉἊἋἌἍἎἏἠἡἢἣἤἥἦἧἨἩἪἫἬἭἮἯὠὡὢὣὤὥὦὧὨὩὪὫὬὭὮὯὰὴὼᾶῆῶ',
    'ᾼῌῼᾴῄᾳῃῳῴᾀᾁᾂᾃᾄᾅᾆᾇᾈᾉᾊᾋᾌᾍᾎᾏᾐᾑᾒᾓᾔᾕᾖᾗᾘᾙᾚᾛᾜᾝᾞᾟᾠᾡᾢᾣᾤᾥᾦᾧᾨᾩᾪᾫᾬᾭᾮᾯᾲῂῲᾷῇῷ',
  ),
  0x0653: ('ا', 'آ'),
  0x0654: ('اويہےە', 'أؤئۂۓۀ'),
  0x0655: ('ا', 'إ'),
  0x093C: ('नरळ', 'ऩऱऴ'),
  0x09BE: ('ে', 'ো'),
  0x09D7: ('ে', 'ৌ'),
  0x0B3E: ('େ', 'ୋ'),
  0x0B56: ('େ', 'ୈ'),
  0x0B57: ('େ', 'ୌ'),
  0x0BBE: ('ெே', 'ொோ'),
  0x0BD7: ('ஒெ', 'ஔௌ'),
  0x0C56: ('ె', 'ై'),
  0x0CC2: ('ೆ', 'ೊ'),
  0x0CD5: ('ಿೆೊ', 'ೀೇೋ'),
  0x0CD6: ('ೆ', 'ೈ'),
  0x0D3E: ('െേ', 'ൊോ'),
  0x0D57: ('െ', 'ൌ'),
  0x0DCA: ('ෙො', 'ේෝ'),
  0x0DCF: ('ෙ', 'ො'),
  0x0DDF: ('ෙ', 'ෞ'),
  0x102E: ('ဥ', 'ဦ'),
  0x1B35: ('ᬅᬇᬉᬋᬍᬑᬺᬼᬾᬿᭂ', 'ᬆᬈᬊᬌᬎᬒᬻᬽᭀᭁᭃ'),
  0x3099: ('うかきくけこさしすせそたちつてとはひふへほゝウカキクケコサシスセソタチツテトハヒフヘホワヰヱヲヽ', 'ゔがぎぐげござじずぜぞだぢづでどばびぶべぼゞヴガギグゲゴザジズゼゾダヂヅデドバビブベボヷヸヹヺヾ'),
  0x309A: ('はひふへほハヒフヘホ', 'ぱぴぷぺぽパピプペポ'),
  0x110BA: ('\u{11099}\u{1109B}\u{110A5}', '\u{1109A}\u{1109C}\u{110AB}'),
  0x11127: ('\u{11131}\u{11132}', '\u{1112E}\u{1112F}'),
  0x1133E: ('\u{11347}', '\u{1134B}'),
  0x11357: ('\u{11347}', '\u{1134C}'),
  0x113B8: ('\u{113C2}', '\u{113C7}'),
  0x113BB: ('\u{11384}', '\u{11385}'),
  0x113C2: ('\u{1138B}\u{113C2}', '\u{1138E}\u{113C5}'),
  0x113C9: ('\u{11382}\u{11390}\u{113C2}', '\u{11383}\u{11391}\u{113C8}'),
  0x114B0: ('\u{114B9}', '\u{114BC}'),
  0x114BA: ('\u{114B9}', '\u{114BB}'),
  0x114BD: ('\u{114B9}', '\u{114BE}'),
  0x115AF: ('\u{115B8}\u{115B9}', '\u{115BA}\u{115BB}'),
  0x11930: ('\u{11935}', '\u{11938}'),
  0x1611E: ('\u{1611E}', '\u{16121}'),
  0x1611F: ('\u{1611E}\u{16121}\u{16122}\u{16129}', '\u{16123}\u{16126}\u{16127}\u{16124}'),
  0x16120: ('\u{1611E}\u{16121}', '\u{16125}\u{16128}'),
  0x16129: ('\u{1611E}', '\u{16122}'),
  0x16D67: ('\u{16D63}\u{16D67}\u{16D69}', '\u{16D69}\u{16D68}\u{16D6A}'),
};
