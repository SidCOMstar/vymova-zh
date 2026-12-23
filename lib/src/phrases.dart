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
  Talk(
    's_where',
    'Де хто',
    'Питаємо й показуємо',
    groups: ['where', 'how'],
    part: 2,
    [
      Say('s_where1', '商店在哪里？', 'shāng diàn zài nǎ lǐ', 'Де магазин?'),
      Say('s_where2', '老师不在这里。', 'lǎo shī bú zài zhè lǐ', 'Учителя тут немає.'),
      Say('s_where3', '那是我们学校。', 'nà shì wǒ men xué xiào', 'То наша школа.'),
      Say('s_where4', '医院很大。', 'yī yuàn hěn dà', 'Лікарня велика.'),
      Say('s_where5', '我们也在这里。', 'wǒ men yě zài zhè lǐ', 'Ми теж тут.'),
    ],
  ),
  Talk(
    's_time',
    'Коли',
    'Година, день, число',
    groups: ['clock', 'date'],
    part: 2,
    [
      Say('s_time1', '现在几点？', 'xiàn zài jǐ diǎn', 'Котра зараз година?'),
      Say(
        's_time2',
        '我下午三点在家。',
        'wǒ xià wǔ sān diǎn zài jiā',
        'О третій дня я вдома.',
      ),
      Say(
        's_time3',
        '明天星期几？',
        'míng tiān xīng qī jǐ',
        'Який завтра день тижня?',
      ),
      Say(
        's_time4',
        '今天不是星期天。',
        'jīn tiān bú shì xīng qī tiān',
        'Сьогодні не неділя.',
      ),
      Say('s_time5', '晚上见！', 'wǎn shang jiàn', 'До вечора!'),
    ],
  ),
  Talk(
    's_learn',
    'Моя китайська',
    'Що вмію, а чого ще ні',
    groups: ['study'],
    part: 2,
    [
      Say('s_learn1', '我学汉语。', 'wǒ xué hàn yǔ', 'Я вчу китайську.'),
      Say(
        's_learn2',
        '我会说，不会写。',
        'wǒ huì shuō bú huì xiě',
        'Говорити вмію, писати ні.',
      ),
      Say(
        's_learn3',
        '他也会写汉字。',
        'tā yě huì xiě hàn zì',
        'Він теж уміє писати ієрогліфи.',
      ),
      Say('s_learn4', '你看什么书？', 'nǐ kàn shén me shū', 'Яку книжку ти читаєш?'),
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
  Talk(
    'd_shop',
    'Купуємо яблука',
    'Ти в магазині',
    groups: ['shop', 'how'],
    part: 2,
    isDialogue: true,
    [
      Say(
        'd_shop1',
        '你好！你想买什么？',
        'nǐ hǎo nǐ xiǎng mǎi shén me',
        'Добрий день! Що хочеш купити?',
        partner: true,
      ),
      Say(
        'd_shop2',
        '我想买苹果。多少钱？',
        'wǒ xiǎng mǎi píng guǒ duō shao qián',
        'Хочу купити яблука. Скільки коштують?',
      ),
      Say('d_shop3', '五块钱。', 'wǔ kuài qián', 'П\'ять юанів.', partner: true),
      Say('d_shop4', '好，我买。', 'hǎo wǒ mǎi', 'Добре, беру.'),
      Say(
        'd_shop5',
        '你也买水吗？',
        'nǐ yě mǎi shuǐ ma',
        'Воду теж береш?',
        partner: true,
      ),
      Say('d_shop6', '不买，谢谢！', 'bù mǎi xiè xie', 'Ні, дякую!'),
    ],
  ),
  Talk(
    'd_time',
    'Коли зустрінемось',
    'Домовляєтеся про суботу',
    groups: ['clock', 'date', 'where'],
    part: 2,
    isDialogue: true,
    [
      Say(
        'd_time1',
        '你星期六忙吗？',
        'nǐ xīng qī liù máng ma',
        'Ти в суботу зайнятий?',
        partner: true,
      ),
      Say(
        'd_time2',
        '上午很忙，下午不忙。',
        'shàng wǔ hěn máng xià wǔ bù máng',
        'До обіду зайнятий, після обіду ні.',
      ),
      Say(
        'd_time3',
        '我们下午去商店，好吗？',
        'wǒ men xià wǔ qù shāng diàn hǎo ma',
        'Ходімо після обіду до магазину, добре?',
        partner: true,
      ),
      Say('d_time4', '好！几点？', 'hǎo jǐ diǎn', 'Добре! О котрій?'),
      Say(
        'd_time5',
        '三点半。',
        'sān diǎn bàn',
        'О пів на четверту.',
        partner: true,
      ),
      Say('d_time6', '好，星期六见！', 'hǎo xīng qī liù jiàn', 'Добре, до суботи!'),
    ],
  ),
  Talk(
    'd_learn',
    'Ти говориш китайською?',
    'Новий знайомий дивується',
    groups: ['study', 'how'],
    part: 2,
    isDialogue: true,
    [
      Say(
        'd_learn1',
        '你会说汉语吗？',
        'nǐ huì shuō hàn yǔ ma',
        'Ти вмієш говорити китайською?',
        partner: true,
      ),
      Say('d_learn2', '会，我学汉语。', 'huì wǒ xué hàn yǔ', 'Так, я вчу китайську.'),
      Say(
        'd_learn3',
        '你的汉语很好！',
        'nǐ de hàn yǔ hěn hǎo',
        'У тебе гарна китайська!',
        partner: true,
      ),
      Say(
        'd_learn4',
        '谢谢！我的老师很好。',
        'xiè xie wǒ de lǎo shī hěn hǎo',
        'Дякую! У мене хороший учитель.',
      ),
      Say(
        'd_learn5',
        '你也会写汉字吗？',
        'nǐ yě huì xiě hàn zì ma',
        'А ієрогліфи теж умієш писати?',
        partner: true,
      ),
      Say(
        'd_learn6',
        '不会。汉字很多！',
        'bú huì hàn zì hěn duō',
        'Ні. Ієрогліфів багато!',
      ),
    ],
  ),
];

List<Talk> get allTalks => [...sentenceSets, ...dialogues];
