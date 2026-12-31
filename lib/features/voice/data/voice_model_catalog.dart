/// Pinned catalog of Telegram TinyASR models hosted on Hugging Face.
///
/// Every file includes its exact compressed byte length and SHA-256 checksum
/// from revision [kTinyAsrHfRevision] so downloads can be verified before
/// extraction.
library;

const String kTinyAsrHfRevision = '0b8ad96c026b90e3d47e20fa2b3d7b0c87a68239';
const String kTinyAsrBaseUrl =
    'https://huggingface.co/TelegramMessenger/TinyASR/resolve/$kTinyAsrHfRevision/models';

const String kSileroVadPackId = 'silero_vad';
const String kTinyParPackId = 'tinypar';
const String kTinyLidPackId = 'tinylid';

enum VoicePackKind { asr, vad, paragrapher, lid }

class VoiceModelPack {
  final String id;
  final String remoteFileName;
  final String localFileName;
  final int compressedBytes;
  final String sha256;
  final VoicePackKind kind;
  final List<String> languageCodes;

  const VoiceModelPack({
    required this.id,
    required this.remoteFileName,
    required this.localFileName,
    required this.compressedBytes,
    required this.sha256,
    required this.kind,
    this.languageCodes = const [],
  });

  String get downloadUrl => '$kTinyAsrBaseUrl/$remoteFileName';

  /// Approximate uncompressed disk footprint for pre-download storage hints.
  int get estimatedInstalledBytes => switch (kind) {
        VoicePackKind.asr => (compressedBytes * 1.12).round(),
        VoicePackKind.vad => (compressedBytes * 1.20).round(),
        VoicePackKind.paragrapher => (compressedBytes * 1.15).round(),
        VoicePackKind.lid => (compressedBytes * 1.15).round(),
      };

  double get compressedMb => compressedBytes / (1024 * 1024);
}

class VoiceLanguageOption {
  final String code;
  final String name;
  final String nativeName;
  final String packId;
  final bool isFeatured;

  const VoiceLanguageOption({
    required this.code,
    required this.name,
    required this.nativeName,
    required this.packId,
    this.isFeatured = false,
  });

  String get shortCode {
    final dash = code.indexOf('-');
    return (dash > 0 ? code.substring(0, dash) : code).toUpperCase();
  }
}

class VoiceDownloadPlan {
  final List<VoiceModelPack> packsToDownload;
  final List<VoiceModelPack> alreadyInstalledPacks;
  final int totalDownloadBytes;
  final int totalInstalledBytesAfter;

  const VoiceDownloadPlan({
    required this.packsToDownload,
    required this.alreadyInstalledPacks,
    required this.totalDownloadBytes,
    required this.totalInstalledBytesAfter,
  });

  bool get needsDownload => packsToDownload.isNotEmpty;
  double get totalDownloadMb => totalDownloadBytes / (1024 * 1024);
  double get totalInstalledMbAfter => totalInstalledBytesAfter / (1024 * 1024);
}

class VoiceModelCatalog {
  VoiceModelCatalog._();

  static const VoiceModelPack sileroVadPack = VoiceModelPack(
    id: kSileroVadPackId,
    remoteFileName: 'silero_vad.onnx.gz',
    localFileName: 'silero_vad.onnx',
    compressedBytes: 1936861,
    sha256: '4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13',
    kind: VoicePackKind.vad,
  );

  static const VoiceModelPack tinyParPack = VoiceModelPack(
    id: kTinyParPackId,
    remoteFileName: 'tinypar.tpar.gz',
    localFileName: 'tinypar.tpar',
    compressedBytes: 714826,
    sha256: 'cc84c450dd4e4fd84932e09f1e4154cced22ce2026a2e949d26ceeca072a4d50',
    kind: VoicePackKind.paragrapher,
  );

  static const VoiceModelPack tinyLidPack = VoiceModelPack(
    id: kTinyLidPackId,
    remoteFileName: 'tinylid.bin.gz',
    localFileName: 'tinylid.bin',
    compressedBytes: 3877996,
    sha256: '40237963d6012b31ac8a62a3efe887f0a1a1a07ed6dd99bf0b3e48b739029876',
    kind: VoicePackKind.lid,
  );

  static const List<VoiceModelPack> packs = [
    sileroVadPack,
    tinyParPack,
    tinyLidPack,
    VoiceModelPack(
      id: 'en-ru-uk',
      remoteFileName: 'en-ru-uk.tzf.gz',
      localFileName: 'en-ru-uk.tzf',
      compressedBytes: 33400935,
      sha256: '5215d4e6c90b9c119f1267862d83833ba5b6ea9c28c5df4ebefe4265e26f2f53',
      kind: VoicePackKind.asr,
      languageCodes: ['en', 'ru', 'uk'],
    ),
    VoiceModelPack(
      id: 'en-es-it-pt',
      remoteFileName: 'en-es-it-pt.tzf.gz',
      localFileName: 'en-es-it-pt.tzf',
      compressedBytes: 32201841,
      sha256: '7f2dcfcf16abd076769291aff538afa48ae08697c1ec69b90c7b9896f28b2e20',
      kind: VoicePackKind.asr,
      languageCodes: ['es', 'it', 'pt'],
    ),
    VoiceModelPack(
      id: 'ta-te-kn-ml',
      remoteFileName: 'ta-te-kn-ml.tzf.gz',
      localFileName: 'ta-te-kn-ml.tzf',
      compressedBytes: 38749394,
      sha256: '650a602c38c3472f0edc7aed79419fa059dc1b8887dc2e49e2333503add04853',
      kind: VoicePackKind.asr,
      languageCodes: ['ta', 'te', 'kn', 'ml'],
    ),
    VoiceModelPack(
      id: 'gu-bn-pa-si-or-as',
      remoteFileName: 'gu-bn-pa-si-or-as.tzf.gz',
      localFileName: 'gu-bn-pa-si-or-as.tzf',
      compressedBytes: 38290793,
      sha256: '5199fb8981ed019731d7baa1b078043607814b9c10ee76f0ef741a4583d9c83d',
      kind: VoicePackKind.asr,
      languageCodes: ['gu', 'bn', 'pa', 'si', 'or', 'as'],
    ),
    VoiceModelPack(
      id: 'fr-de',
      remoteFileName: 'fr-de.tzf.gz',
      localFileName: 'fr-de.tzf',
      compressedBytes: 32274593,
      sha256: 'bad824503ae2250abab9004e36e863746e540209e01200a2294314e185a6b226',
      kind: VoicePackKind.asr,
      languageCodes: ['fr', 'de'],
    ),
    VoiceModelPack(
      id: 'zh',
      remoteFileName: 'zh.tzf.gz',
      localFileName: 'zh.tzf',
      compressedBytes: 37248428,
      sha256: '533cd1ccf30fc6f4e0308dfa81f80f0323bacc51a927c1850a24e7a8e176bb59',
      kind: VoicePackKind.asr,
      languageCodes: ['zh-Hans', 'zh-Hant'],
    ),
    VoiceModelPack(
      id: 'hi-mr-ur',
      remoteFileName: 'hi-mr-ur.tzf.gz',
      localFileName: 'hi-mr-ur.tzf',
      compressedBytes: 31845582,
      sha256: 'e3e961db0dfb0fc7508b70015280a1e7aae97d5a458840ca08b7d475e59a94ed',
      kind: VoicePackKind.asr,
      languageCodes: ['hi', 'mr', 'ur'],
    ),
    VoiceModelPack(
      id: 'ar',
      remoteFileName: 'ar.tzf.gz',
      localFileName: 'ar.tzf',
      compressedBytes: 31288180,
      sha256: 'ab77dcb6a17fd2b4b0d0ecf1534f6b1147ab28dbabcd6e5a4c4340bdd5eeb4e3',
      kind: VoicePackKind.asr,
      languageCodes: [
        'ar',
        'ar-EG',
        'ar-Levantine',
        'ar-Gulf',
        'ar-IQ',
        'ar-MA',
        'ar-DZ',
        'ar-TN',
        'ar-LY',
        'ar-SD',
        'ar-YE',
        'ar-MR',
      ],
    ),
    VoiceModelPack(
      id: 'id-ms',
      remoteFileName: 'id-ms.tzf.gz',
      localFileName: 'id-ms.tzf',
      compressedBytes: 31307736,
      sha256: '5f4dc3a9a59b4ffbac3dfcef3cbd487c1859cb3967f38c1400e7a85230ae7eac',
      kind: VoicePackKind.asr,
      languageCodes: ['id', 'ms'],
    ),
    VoiceModelPack(
      id: 'tr-az',
      remoteFileName: 'tr-az.tzf.gz',
      localFileName: 'tr-az.tzf',
      compressedBytes: 31313496,
      sha256: '8c24de3262e4615cb0734a32be7ebf9e48eaddf60d9a9bfd4f95d16bb0691a78',
      kind: VoicePackKind.asr,
      languageCodes: ['tr', 'az'],
    ),
    VoiceModelPack(
      id: 'pl-cs-sk',
      remoteFileName: 'pl-cs-sk.tzf.gz',
      localFileName: 'pl-cs-sk.tzf',
      compressedBytes: 31813763,
      sha256: '66ecf9a7b787e9dc77e8b1eb56357e38f309101ea8c531825b34961f8da891fd',
      kind: VoicePackKind.asr,
      languageCodes: ['pl', 'cs', 'sk'],
    ),
    VoiceModelPack(
      id: 'bg-sr-hr-bs-sl-mk',
      remoteFileName: 'bg-sr-hr-bs-sl-mk.tzf.gz',
      localFileName: 'bg-sr-hr-bs-sl-mk.tzf',
      compressedBytes: 36792910,
      sha256: '5a0818f88129b4ca15a6e5684901329a056661d9b8b8025d69ac8bb242d9d189',
      kind: VoicePackKind.asr,
      languageCodes: ['bg', 'sr', 'hr', 'bs', 'sl', 'mk'],
    ),
    VoiceModelPack(
      id: 'ko',
      remoteFileName: 'ko.tzf.gz',
      localFileName: 'ko.tzf',
      compressedBytes: 37771646,
      sha256: '90628502ceb88b0d06f7d47a0d01f2a2c5be7ff5df940050c8a58837396a24f0',
      kind: VoicePackKind.asr,
      languageCodes: ['ko'],
    ),
    VoiceModelPack(
      id: 'vi',
      remoteFileName: 'vi.tzf.gz',
      localFileName: 'vi.tzf',
      compressedBytes: 36794068,
      sha256: '57435cb0ccc03aabd571b15fe550dcb5474f7abc75d4e7f541aaa7d5cf6d25fe',
      kind: VoicePackKind.asr,
      languageCodes: ['vi'],
    ),
    VoiceModelPack(
      id: 'nl-sv-no-da-is-af',
      remoteFileName: 'nl-sv-no-da-is-af.tzf.gz',
      localFileName: 'nl-sv-no-da-is-af.tzf',
      compressedBytes: 38278216,
      sha256: 'f3953e13b986071c11fc333ae6d9ca973fc0a67e9364fb5203e4ac7082e8d234',
      kind: VoicePackKind.asr,
      languageCodes: ['nl', 'sv', 'no-Bokmål', 'no-Nynorsk', 'da', 'is', 'af'],
    ),
    VoiceModelPack(
      id: 'ja',
      remoteFileName: 'ja.tzf.gz',
      localFileName: 'ja.tzf',
      compressedBytes: 38764152,
      sha256: 'a45ae9ceefd835f445129186d305162ee40a2c7603b2c8bd762e4a51cbb303d7',
      kind: VoicePackKind.asr,
      languageCodes: ['ja'],
    ),
    VoiceModelPack(
      id: 'he',
      remoteFileName: 'he.tzf.gz',
      localFileName: 'he.tzf',
      compressedBytes: 37799563,
      sha256: 'dcda824d137c690816796803af6dfccaab82beb3a1d9387e446803b12aa2d365',
      kind: VoicePackKind.asr,
      languageCodes: ['he'],
    ),
    VoiceModelPack(
      id: 'kk-ky',
      remoteFileName: 'kk-ky.tzf.gz',
      localFileName: 'kk-ky.tzf',
      compressedBytes: 37766858,
      sha256: '9af0bc3bb49824d7c5e02a9f81118b19d5d8984af75479a8ab18e8e0ccc7bd12',
      kind: VoicePackKind.asr,
      languageCodes: ['kk', 'ky'],
    ),
    VoiceModelPack(
      id: 'th-lo',
      remoteFileName: 'th-lo.tzf.gz',
      localFileName: 'th-lo.tzf',
      compressedBytes: 36804870,
      sha256: '0293cfe94a3a344c308365e348570427d6436f7bcc737da961d69eedc4c2b7d8',
      kind: VoicePackKind.asr,
      languageCodes: ['th', 'lo'],
    ),
    VoiceModelPack(
      id: 'my',
      remoteFileName: 'my.tzf.gz',
      localFileName: 'my.tzf',
      compressedBytes: 35838550,
      sha256: 'd0deec7b8c745e5f66424c3b98e745d300b0c5f881372a040216dfcbdffda7ce',
      kind: VoicePackKind.asr,
      languageCodes: ['my'],
    ),
    VoiceModelPack(
      id: 'hu-fi-et',
      remoteFileName: 'hu-fi-et.tzf.gz',
      localFileName: 'hu-fi-et.tzf',
      compressedBytes: 37774766,
      sha256: '1a9748a89206e1dd0d34111d36e9c26e6ce81118da9258287601adcaaebca353',
      kind: VoicePackKind.asr,
      languageCodes: ['hu', 'fi', 'et'],
    ),
    VoiceModelPack(
      id: 'ro-sq',
      remoteFileName: 'ro-sq.tzf.gz',
      localFileName: 'ro-sq.tzf',
      compressedBytes: 36809390,
      sha256: '3ded1e7a2330cf38ebabbf1521d90f91ab6f3c32fbf01be009910fc190546d91',
      kind: VoicePackKind.asr,
      languageCodes: ['ro', 'sq'],
    ),
    VoiceModelPack(
      id: 'el',
      remoteFileName: 'el.tzf.gz',
      localFileName: 'el.tzf',
      compressedBytes: 35845004,
      sha256: 'd3f8672c1908d2bcc34c92ee33b32ea89deea0c0e94559b923d5b4a7f3cc2361',
      kind: VoicePackKind.asr,
      languageCodes: ['el'],
    ),
    VoiceModelPack(
      id: 'ka-hy',
      remoteFileName: 'ka-hy.tzf.gz',
      localFileName: 'ka-hy.tzf',
      compressedBytes: 36813389,
      sha256: '28977ea8f4dae34968e1bc8f717dc8c34773fdbad97e5991c4fa369e22e5d73b',
      kind: VoicePackKind.asr,
      languageCodes: ['ka', 'hy'],
    ),
    VoiceModelPack(
      id: 'yue',
      remoteFileName: 'yue.tzf.gz',
      localFileName: 'yue.tzf',
      compressedBytes: 39728127,
      sha256: '8e7cce5aed5c546930259bb7f0eb5073b72194c2a403775b5b30e00c32fec29e',
      kind: VoicePackKind.asr,
      languageCodes: ['yue'],
    ),
    VoiceModelPack(
      id: 'lt-lv',
      remoteFileName: 'lt-lv.tzf.gz',
      localFileName: 'lt-lv.tzf',
      compressedBytes: 36807639,
      sha256: '908d833e27a77289c20ff114b9567e45836d33eb7b79af037df649906b7d6991',
      kind: VoicePackKind.asr,
      languageCodes: ['lt', 'lv'],
    ),
    VoiceModelPack(
      id: 'ku',
      remoteFileName: 'ku.tzf.gz',
      localFileName: 'ku.tzf',
      compressedBytes: 36787158,
      sha256: '142e1985f19571e75761fecd7d40d27d67f6c21090e4245cdebbb28205b08ae8',
      kind: VoicePackKind.asr,
      languageCodes: ['ku-Kurmanji', 'ku-Sorani'],
    ),
    VoiceModelPack(
      id: 'tt-ba',
      remoteFileName: 'tt-ba.tzf.gz',
      localFileName: 'tt-ba.tzf',
      compressedBytes: 37754681,
      sha256: '3417ec872ce7cd9fff0935534a01d788d05b66d5c3e1b6c84f2b46d020442052',
      kind: VoicePackKind.asr,
      languageCodes: ['tt', 'ba'],
    ),
    VoiceModelPack(
      id: 'mn',
      remoteFileName: 'mn.tzf.gz',
      localFileName: 'mn.tzf',
      compressedBytes: 36715471,
      sha256: '4ad0c074a4996f2e7de27a96504b5967fb53dc218b1c701c7c7b34d87f50f295',
      kind: VoicePackKind.asr,
      languageCodes: ['mn'],
    ),
    VoiceModelPack(
      id: 'tg',
      remoteFileName: 'tg.tzf.gz',
      localFileName: 'tg.tzf',
      compressedBytes: 36742394,
      sha256: '362f72d70df36b7c7dfeb78b440165d2c3035468dcb39eed0997aa371ebe2f69',
      kind: VoicePackKind.asr,
      languageCodes: ['tg'],
    ),
    VoiceModelPack(
      id: 'tk',
      remoteFileName: 'tk.tzf.gz',
      localFileName: 'tk.tzf',
      compressedBytes: 36778359,
      sha256: '17c8a03f92f6a80f3d20536fea81b685b8fe801f7b2226c767cf0f27fb27c967',
      kind: VoicePackKind.asr,
      languageCodes: ['tk'],
    ),
    VoiceModelPack(
      id: 'am',
      remoteFileName: 'am.tzf.gz',
      localFileName: 'am.tzf',
      compressedBytes: 36730123,
      sha256: '51a75b6df8bdc1b1d220015c5a9849499dfe63b8e1c59b7e9d4fa5777f6bb827',
      kind: VoicePackKind.asr,
      languageCodes: ['am'],
    ),
    VoiceModelPack(
      id: 'be',
      remoteFileName: 'be.tzf.gz',
      localFileName: 'be.tzf',
      compressedBytes: 36771925,
      sha256: '550c75a2e67f7d9a8f9a294a30d174ea3d4e6823035ce7905581f034c406f744',
      kind: VoicePackKind.asr,
      languageCodes: ['be'],
    ),
    VoiceModelPack(
      id: 'uz',
      remoteFileName: 'uz.tzf.gz',
      localFileName: 'uz.tzf',
      compressedBytes: 34192838,
      sha256: '28593eb4d94907077162a508c3953913e25ee1ae7e1c49888812e86e4a955546',
      kind: VoicePackKind.asr,
      languageCodes: ['uz-Latn', 'uz-Cyrl'],
    ),
    VoiceModelPack(
      id: 'fa',
      remoteFileName: 'fa.tzf.gz',
      localFileName: 'fa.tzf',
      compressedBytes: 35815690,
      sha256: '88dce8f9af55e337f325834222808017fe5764a35e5a8ac52375b4779808e71f',
      kind: VoicePackKind.asr,
      languageCodes: ['fa'],
    ),
    VoiceModelPack(
      id: 'en-km',
      remoteFileName: 'en-km.tzf.gz',
      localFileName: 'en-km.tzf',
      compressedBytes: 30127841,
      sha256: '3c967ecf85208ef859f8610084df306b844f01a82f072aeda1413f960774d590',
      kind: VoicePackKind.asr,
      languageCodes: ['km'],
    ),
    VoiceModelPack(
      id: 'bn',
      remoteFileName: 'bn.tzf.gz',
      localFileName: 'bn.tzf',
      compressedBytes: 35834382,
      sha256: 'acf676cdf33b97072f83224a5af7af105f1a4d86d7e448b6a4afc5d387cba791',
      kind: VoicePackKind.asr,
      languageCodes: ['bn'],
    ),
  ];

  /// Full searchable language catalog. Note upstream rule: English maps
  /// strictly to `en-ru-uk` (`en-es-it-pt` is for Spanish/Italian/Portuguese).
  static const List<VoiceLanguageOption> languages = [
    // Featured / app locales + regional languages
    VoiceLanguageOption(code: 'en', name: 'English', nativeName: 'English', packId: 'en-ru-uk', isFeatured: true),
    VoiceLanguageOption(code: 'ta', name: 'Tamil', nativeName: 'தமிழ்', packId: 'ta-te-kn-ml', isFeatured: true),
    VoiceLanguageOption(code: 'si', name: 'Sinhala', nativeName: 'සිංහල', packId: 'gu-bn-pa-si-or-as', isFeatured: true),
    VoiceLanguageOption(code: 'es', name: 'Spanish', nativeName: 'Español', packId: 'en-es-it-pt', isFeatured: true),
    VoiceLanguageOption(code: 'fr', name: 'French', nativeName: 'Français', packId: 'fr-de', isFeatured: true),
    VoiceLanguageOption(code: 'de', name: 'German', nativeName: 'Deutsch', packId: 'fr-de', isFeatured: true),
    VoiceLanguageOption(code: 'pt', name: 'Portuguese', nativeName: 'Português', packId: 'en-es-it-pt', isFeatured: true),
    VoiceLanguageOption(code: 'ru', name: 'Russian', nativeName: 'Русский', packId: 'en-ru-uk', isFeatured: true),
    VoiceLanguageOption(code: 'zh-Hans', name: 'Chinese (Simplified)', nativeName: '简体中文', packId: 'zh', isFeatured: true),

    // Additional supported languages
    VoiceLanguageOption(code: 'zh-Hant', name: 'Chinese (Traditional)', nativeName: '繁體中文', packId: 'zh'),
    VoiceLanguageOption(code: 'yue', name: 'Cantonese', nativeName: '廣東話', packId: 'yue'),
    VoiceLanguageOption(code: 'hi', name: 'Hindi', nativeName: 'हिन्दी', packId: 'hi-mr-ur'),
    VoiceLanguageOption(code: 'ur', name: 'Urdu', nativeName: 'اردو', packId: 'hi-mr-ur'),
    VoiceLanguageOption(code: 'mr', name: 'Marathi', nativeName: 'मराठी', packId: 'hi-mr-ur'),
    VoiceLanguageOption(code: 'te', name: 'Telugu', nativeName: 'తెలుగు', packId: 'ta-te-kn-ml'),
    VoiceLanguageOption(code: 'kn', name: 'Kannada', nativeName: 'ಕನ್ನಡ', packId: 'ta-te-kn-ml'),
    VoiceLanguageOption(code: 'ml', name: 'Malayalam', nativeName: 'മലയാളം', packId: 'ta-te-kn-ml'),
    VoiceLanguageOption(code: 'bn', name: 'Bengali', nativeName: 'বাংলা', packId: 'gu-bn-pa-si-or-as'),
    VoiceLanguageOption(code: 'gu', name: 'Gujarati', nativeName: 'ગુજરાતી', packId: 'gu-bn-pa-si-or-as'),
    VoiceLanguageOption(code: 'pa', name: 'Punjabi', nativeName: 'ਪੰਜਾਬੀ', packId: 'gu-bn-pa-si-or-as'),
    VoiceLanguageOption(code: 'or', name: 'Odia', nativeName: 'ଓଡ଼ିଆ', packId: 'gu-bn-pa-si-or-as'),
    VoiceLanguageOption(code: 'as', name: 'Assamese', nativeName: 'অসমীয়া', packId: 'gu-bn-pa-si-or-as'),
    VoiceLanguageOption(code: 'ar', name: 'Arabic', nativeName: 'العربية', packId: 'ar'),
    VoiceLanguageOption(code: 'it', name: 'Italian', nativeName: 'Italiano', packId: 'en-es-it-pt'),
    VoiceLanguageOption(code: 'uk', name: 'Ukrainian', nativeName: 'Українська', packId: 'en-ru-uk'),
    VoiceLanguageOption(code: 'ja', name: 'Japanese', nativeName: '日本語', packId: 'ja'),
    VoiceLanguageOption(code: 'ko', name: 'Korean', nativeName: '한국어', packId: 'ko'),
    VoiceLanguageOption(code: 'vi', name: 'Vietnamese', nativeName: 'Tiếng Việt', packId: 'vi'),
    VoiceLanguageOption(code: 'id', name: 'Indonesian', nativeName: 'Bahasa Indonesia', packId: 'id-ms'),
    VoiceLanguageOption(code: 'ms', name: 'Malay', nativeName: 'Bahasa Melayu', packId: 'id-ms'),
    VoiceLanguageOption(code: 'th', name: 'Thai', nativeName: 'ไทย', packId: 'th-lo'),
    VoiceLanguageOption(code: 'lo', name: 'Lao', nativeName: 'ລາວ', packId: 'th-lo'),
    VoiceLanguageOption(code: 'my', name: 'Burmese', nativeName: 'မြန်မာ', packId: 'my'),
    VoiceLanguageOption(code: 'km', name: 'Khmer', nativeName: 'ខ្មែរ', packId: 'en-km'),
    VoiceLanguageOption(code: 'tr', name: 'Turkish', nativeName: 'Türkçe', packId: 'tr-az'),
    VoiceLanguageOption(code: 'az', name: 'Azerbaijani', nativeName: 'Azərbaycanca', packId: 'tr-az'),
    VoiceLanguageOption(code: 'fa', name: 'Persian', nativeName: 'فارسی', packId: 'fa'),
    VoiceLanguageOption(code: 'he', name: 'Hebrew', nativeName: 'עברית', packId: 'he'),
    VoiceLanguageOption(code: 'nl', name: 'Dutch', nativeName: 'Nederlands', packId: 'nl-sv-no-da-is-af'),
    VoiceLanguageOption(code: 'sv', name: 'Swedish', nativeName: 'Svenska', packId: 'nl-sv-no-da-is-af'),
    VoiceLanguageOption(code: 'no-Bokmål', name: 'Norwegian (Bokmål)', nativeName: 'Norsk Bokmål', packId: 'nl-sv-no-da-is-af'),
    VoiceLanguageOption(code: 'no-Nynorsk', name: 'Norwegian (Nynorsk)', nativeName: 'Norsk Nynorsk', packId: 'nl-sv-no-da-is-af'),
    VoiceLanguageOption(code: 'da', name: 'Danish', nativeName: 'Dansk', packId: 'nl-sv-no-da-is-af'),
    VoiceLanguageOption(code: 'is', name: 'Icelandic', nativeName: 'Íslenska', packId: 'nl-sv-no-da-is-af'),
    VoiceLanguageOption(code: 'af', name: 'Afrikaans', nativeName: 'Afrikaans', packId: 'nl-sv-no-da-is-af'),
    VoiceLanguageOption(code: 'pl', name: 'Polish', nativeName: 'Polski', packId: 'pl-cs-sk'),
    VoiceLanguageOption(code: 'cs', name: 'Czech', nativeName: 'Čeština', packId: 'pl-cs-sk'),
    VoiceLanguageOption(code: 'sk', name: 'Slovak', nativeName: 'Slovenčina', packId: 'pl-cs-sk'),
    VoiceLanguageOption(code: 'bg', name: 'Bulgarian', nativeName: 'Български', packId: 'bg-sr-hr-bs-sl-mk'),
    VoiceLanguageOption(code: 'sr', name: 'Serbian', nativeName: 'Српски', packId: 'bg-sr-hr-bs-sl-mk'),
    VoiceLanguageOption(code: 'hr', name: 'Croatian', nativeName: 'Hrvatski', packId: 'bg-sr-hr-bs-sl-mk'),
    VoiceLanguageOption(code: 'bs', name: 'Bosnian', nativeName: 'Bosanski', packId: 'bg-sr-hr-bs-sl-mk'),
    VoiceLanguageOption(code: 'sl', name: 'Slovenian', nativeName: 'Slovenščina', packId: 'bg-sr-hr-bs-sl-mk'),
    VoiceLanguageOption(code: 'mk', name: 'Macedonian', nativeName: 'Македонски', packId: 'bg-sr-hr-bs-sl-mk'),
    VoiceLanguageOption(code: 'hu', name: 'Hungarian', nativeName: 'Magyar', packId: 'hu-fi-et'),
    VoiceLanguageOption(code: 'fi', name: 'Finnish', nativeName: 'Suomi', packId: 'hu-fi-et'),
    VoiceLanguageOption(code: 'et', name: 'Estonian', nativeName: 'Eesti', packId: 'hu-fi-et'),
    VoiceLanguageOption(code: 'ro', name: 'Romanian', nativeName: 'Română', packId: 'ro-sq'),
    VoiceLanguageOption(code: 'sq', name: 'Albanian', nativeName: 'Shqip', packId: 'ro-sq'),
    VoiceLanguageOption(code: 'el', name: 'Greek', nativeName: 'Ελληνικά', packId: 'el'),
    VoiceLanguageOption(code: 'lt', name: 'Lithuanian', nativeName: 'Lietuvių', packId: 'lt-lv'),
    VoiceLanguageOption(code: 'lv', name: 'Latvian', nativeName: 'Latviešu', packId: 'lt-lv'),
    VoiceLanguageOption(code: 'be', name: 'Belarusian', nativeName: 'Беларуская', packId: 'be'),
    VoiceLanguageOption(code: 'ka', name: 'Georgian', nativeName: 'ქართული', packId: 'ka-hy'),
    VoiceLanguageOption(code: 'hy', name: 'Armenian', nativeName: 'Հայերեն', packId: 'ka-hy'),
    VoiceLanguageOption(code: 'kk', name: 'Kazakh', nativeName: 'Қазақша', packId: 'kk-ky'),
    VoiceLanguageOption(code: 'ky', name: 'Kyrgyz', nativeName: 'Кыргызча', packId: 'kk-ky'),
    VoiceLanguageOption(code: 'uz-Latn', name: 'Uzbek (Latin)', nativeName: "O'zbek", packId: 'uz'),
    VoiceLanguageOption(code: 'uz-Cyrl', name: 'Uzbek (Cyrillic)', nativeName: 'Ўзбекча', packId: 'uz'),
    VoiceLanguageOption(code: 'tg', name: 'Tajik', nativeName: 'Тоҷикӣ', packId: 'tg'),
    VoiceLanguageOption(code: 'tk', name: 'Turkmen', nativeName: 'Türkmençe', packId: 'tk'),
    VoiceLanguageOption(code: 'tt', name: 'Tatar', nativeName: 'Татарча', packId: 'tt-ba'),
    VoiceLanguageOption(code: 'ba', name: 'Bashkir', nativeName: 'Башҡортса', packId: 'tt-ba'),
    VoiceLanguageOption(code: 'mn', name: 'Mongolian', nativeName: 'Монгол', packId: 'mn'),
    VoiceLanguageOption(code: 'am', name: 'Amharic', nativeName: 'አማርኛ', packId: 'am'),
    VoiceLanguageOption(code: 'ku-Kurmanji', name: 'Kurdish (Kurmanji)', nativeName: 'Kurmancî', packId: 'ku'),
    VoiceLanguageOption(code: 'ku-Sorani', name: 'Kurdish (Sorani)', nativeName: 'سۆرانی', packId: 'ku'),
  ];

  static final Map<String, VoiceModelPack> _packById = {
    for (final p in packs) p.id: p,
  };

  static final Map<String, VoiceLanguageOption> _langByCode = {
    for (final l in languages) l.code.toLowerCase(): l,
  };

  static VoiceModelPack? packById(String id) => _packById[id];

  static VoiceLanguageOption? languageByCode(String code) {
    final normalized = code.trim().toLowerCase();
    if (normalized == 'zh') return _langByCode['zh-hans'];
    if (normalized == 'uz') return _langByCode['uz-latn'];
    return _langByCode[normalized];
  }

  static List<VoiceLanguageOption> featuredLanguages() =>
      languages.where((l) => l.isFeatured).toList(growable: false);

  static List<VoiceLanguageOption> installedLanguagesForPacks(
    Set<String> installedPackIds, {
    List<String> preferredSelection = const [],
  }) {
    if (!installedPackIds.contains(kSileroVadPackId)) return const [];
    final preferred = preferredSelection
        .map((c) => languageByCode(c))
        .whereType<VoiceLanguageOption>()
        .where((l) => installedPackIds.contains(l.packId))
        .toList();
    if (preferred.isNotEmpty) return preferred;
    return languages
        .where((l) => installedPackIds.contains(l.packId))
        .toList(growable: false);
  }

  static List<VoiceLanguageOption> searchLanguages(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return languages;
    return languages.where((l) {
      return l.name.toLowerCase().contains(q) ||
          l.nativeName.toLowerCase().contains(q) ||
          l.code.toLowerCase().contains(q) ||
          l.packId.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  /// Resolves deduplicated download packs needed for [selectedLanguages].
  static VoiceDownloadPlan resolveDownloadPlan({
    required Set<String> selectedLanguages,
    required Set<String> installedPackIds,
    bool includeParagrapher = true,
    bool includeAutoDetect = false,
  }) {
    final requiredIds = <String>{};

    for (final code in selectedLanguages) {
      final option = languageByCode(code);
      if (option != null) {
        requiredIds.add(option.packId);
      }
    }

    if (requiredIds.isNotEmpty) {
      requiredIds.add(kSileroVadPackId);
      if (includeParagrapher) {
        requiredIds.add(kTinyParPackId);
      }
      if (includeAutoDetect && selectedLanguages.length >= 2) {
        requiredIds.add(kTinyLidPackId);
      }
    }

    final toDownload = <VoiceModelPack>[];
    final alreadyInstalled = <VoiceModelPack>[];
    var totalDownloadBytes = 0;
    var totalInstalledBytes = 0;

    for (final id in requiredIds) {
      final pack = packById(id);
      if (pack == null) continue;
      totalInstalledBytes += pack.estimatedInstalledBytes;
      if (installedPackIds.contains(id)) {
        alreadyInstalled.add(pack);
      } else {
        toDownload.add(pack);
        totalDownloadBytes += pack.compressedBytes;
      }
    }

    return VoiceDownloadPlan(
      packsToDownload: toDownload,
      alreadyInstalledPacks: alreadyInstalled,
      totalDownloadBytes: totalDownloadBytes,
      totalInstalledBytesAfter: totalInstalledBytes,
    );
  }
}
