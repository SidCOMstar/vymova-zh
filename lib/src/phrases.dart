/// Розділ «Речення та діалоги»: цілі фрази, які кажуть уголос.
///
/// Кожна фраза має свій id і озвучку assets/audio/`p_<id>.ogg`. Репліки
/// співрозмовника (partner: true) озвучує чоловічий голос, решту жіночий.
library;

class Say {
  const Say(this.id, this.zh, this.pinyin, this.uk, {this.partner = false});

  final String id;
  final String zh;
  final String pinyin;
  final String uk;

  /// Репліка співрозмовника в діалозі (за замовчуванням говориш ти).
  final bool partner;

  String get asset => 'assets/audio/p_$id.ogg';
}

/// Набір речень або діалог.
class Talk {
  const Talk(
    this.id,
    this.title,
    this.about,
    this.lines, {
    required this.groups,
    this.level = '1',
    this.isDialogue = false,
    this.part = 1,
  });

  final String id;
  final String title;

  /// Ситуація, коротко українською.
  final String about;
  final List<Say> lines;

  /// Id рівня з words.dart.
  final String level;

  /// Групи слів, на яких побудовані фрази.
  final List<String> groups;
  final bool isDialogue;

  /// Частина рівня, як у WordGroup.part.
  final int part;
}

const sentenceSets = <Talk>[
  Talk(
    's_who',
    'Хто є хто',
    'Кажемо, хто ми',
    groups: ['people', 'who'],
    [
      Say('s_who1', '我是学生。', 'wǒ shì xué sheng', 'Я студент.'),
      Say('s_who2', '她不是老师。', 'tā bú shì lǎo shī', 'Вона не вчителька.'),
      Say('s_who3', '你是中国人吗？', 'nǐ shì zhōng guó rén ma', 'Ти з Китаю?'),
      Say('s_who4', '他是我的朋友。', 'tā shì wǒ de péng you', 'Він мій друг.'),
      Say('s_who5', '你叫什么名字？', 'nǐ jiào shén me míng zi', 'Як тебе звати?'),
    ],
  ),
  Talk(
    's_eat',
    'Їмо і п\'ємо',
    'Чого хочеться',
    groups: ['food', 'numbers'],
    [
      Say('s_eat1', '我想喝茶。', 'wǒ xiǎng hē chá', 'Я хочу випити чаю.'),
      Say('s_eat2', '他不吃米饭。', 'tā bù chī mǐ fàn', 'Він не їсть рису.'),
      Say(
        's_eat3',
        '我有两个苹果。',
        'wǒ yǒu liǎng gè píng guǒ',
        'У мене два яблука.',
      ),
      Say('s_eat4', '你想吃什么？', 'nǐ xiǎng chī shén me', 'Що ти хочеш з\'їсти?'),
      Say('s_eat5', '我们没有水。', 'wǒ men méi yǒu shuǐ', 'У нас немає води.'),
    ],
  ),
  Talk(
    's_day',
    'Мій день',
    'Сьогодні й завтра',
    groups: ['day', 'family'],
    [
      Say('s_day1', '我今天在家。', 'wǒ jīn tiān zài jiā', 'Я сьогодні вдома.'),
      Say(
        's_day2',
        '姐姐明天去学校。',
        'jiě jie míng tiān qù xué xiào',
        'Старша сестра завтра йде до школи.',
      ),
      Say('s_day3', '你明天去吗？', 'nǐ míng tiān qù ma', 'Ти завтра йдеш?'),
      Say('s_day4', '爸爸今天不去。', 'bà ba jīn tiān bú qù', 'Тато сьогодні не йде.'),
    ],
  ),
];

const dialogues = <Talk>[
  Talk(
    'd_meet',
    'Знайомство',
    'Ви вперше говорите',
    groups: ['hello', 'who'],
    isDialogue: true,
    [
      Say('d_meet1', '你好！', 'nǐ hǎo', 'Привіт!', partner: true),
      Say('d_meet2', '你好！', 'nǐ hǎo', 'Привіт!'),
      Say(
        'd_meet3',
        '你叫什么名字？',
        'nǐ jiào shén me míng zi',
        'Як тебе звати?',
        partner: true,
      ),
      Say(
        'd_meet4',
        '我叫安娜。你呢？',
        'wǒ jiào ān nà nǐ ne',
        'Мене звати Анна. А тебе?',
      ),
      Say(
        'd_meet5',
        '我叫王明。你是学生吗？',
        'wǒ jiào wáng míng nǐ shì xué sheng ma',
        'Мене звати Ван Мін. Ти студентка?',
        partner: true,
      ),
      Say('d_meet6', '是，我是学生。', 'shì wǒ shì xué sheng', 'Так, я студентка.'),
    ],
  ),
  Talk(
    'd_tea',
    'У гостях',
    'Тобі пропонують напій',
    groups: ['food', 'hello'],
    isDialogue: true,
    [
      Say(
        'd_tea1',
        '你想喝什么？',
        'nǐ xiǎng hē shén me',
        'Що будеш пити?',
        partner: true,
      ),
      Say('d_tea2', '我想喝茶。', 'wǒ xiǎng hē chá', 'Я хочу чаю.'),
      Say(
        'd_tea3',
        '对不起，我没有茶。',
        'duì bu qǐ wǒ méi yǒu chá',
        'Вибач, у мене немає чаю.',
        partner: true,
      ),
      Say(
        'd_tea4',
        '没关系，我喝水。',
        'méi guān xi wǒ hē shuǐ',
        'Нічого, я вип\'ю води.',
      ),
      Say('d_tea5', '好！', 'hǎo', 'Добре!', partner: true),
      Say('d_tea6', '谢谢！', 'xiè xie', 'Дякую!'),
    ],
  ),
  Talk(
    'd_school',
    'Плани на завтра',
    'Домовляєтеся з другом',
    groups: ['day'],
    isDialogue: true,
    [
      Say(
        'd_school1',
        '你明天去学校吗？',
        'nǐ míng tiān qù xué xiào ma',
        'Ти завтра йдеш до школи?',
        partner: true,
      ),
      Say(
        'd_school2',
        '我明天不去学校。',
        'wǒ míng tiān bú qù xué xiào',
        'Я завтра не йду до школи.',
      ),
      Say(
        'd_school3',
        '你明天在家吗？',
        'nǐ míng tiān zài jiā ma',
        'Ти завтра вдома?',
        partner: true,
      ),
      Say('d_school4', '是，我在家。', 'shì wǒ zài jiā', 'Так, я вдома.'),
      Say(
        'd_school5',
        '好，明天见！',
        'hǎo míng tiān jiàn',
        'Добре, до завтра!',
        partner: true,
      ),
      Say('d_school6', '再见！', 'zài jiàn', 'Бувай!'),
    ],
  ),
];

List<Talk> get allTalks => [...sentenceSets, ...dialogues];
