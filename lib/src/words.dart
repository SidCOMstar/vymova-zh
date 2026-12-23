/// Слова Vymova ZH за рівнями HSK 3.0.
///
/// Озвучка: assets/audio/`w_<id>.ogg` (слово) і `s_<id>.ogg` (речення),
/// тому id пишемо латинкою. Нові слова озвучує tools/audio/make_audio.py.
library;

class Word {
  const Word(
    this.id,
    this.zh,
    this.pinyin,
    this.uk,
    this.sentence,
    this.sentencePinyin,
    this.sentenceUk, {
    this.literal,
    this.tip,
  });

  final String id;

  /// Ієрогліфи, спрощені.
  final String zh;

  /// Один склад на ієрогліф, через пробіл. 不 і 一 пишемо так, як вони
  /// звучать поруч (bú shì), решту — зі словниковими тонами.
  final String pinyin;
  final String uk;
  final String sentence;
  final String sentencePinyin;
  final String sentenceUk;

  /// Дослівний переклад речення, щоб було видно порядок слів.
  final String? literal;

  /// Підказка українською: звук або вживання.
  final String? tip;
}

class WordGroup {
  const WordGroup(
    this.id,
    this.title,
    this.words, {
    this.level = '1',
    this.part = 1,
  });

  final String id;
  final String title;
  final List<Word> words;

  /// Id рівня з [levels].
  final String level;

  /// Частина рівня.
  final int part;
}

class Level {
  const Level(this.id, this.title, this.about);

  final String id;
  final String title;
  final String about;
}

/// Рівні по порядку. Новий рівень додавати в кінець.
const levels = <Level>[Level('1', 'HSK 1', 'Перші 50 слів')];

Level levelById(String id) => levels.firstWhere((l) => l.id == id);

List<WordGroup> groupsOfLevel(String id) =>
    groups.where((g) => g.level == id).toList();

/// Номери частин рівня по порядку: [1], [1, 2]…
List<int> partsOfLevel(String id) =>
    {for (final g in groupsOfLevel(id)) g.part}.toList()..sort();

const _x = 'x: щось між «с» та «ш». Язик біля нижніх зубів, губи усміхнені.';
const _sh = 'sh: тверде «ш», кінчик язика загнутий угору.';
const _zh = 'zh: як «дж» без дзвону, кінчик язика загнутий угору.';
const _ch = 'ch: як тверде «ч» із сильним видихом, кінчик язика вгору.';
const _h = 'h: глибоке «х», не українське «г».';
const _p = 'p: «п» із сильним видихом. Без видиху вийде b.';
const _q = 'q: м\'яке «ч» з видихом, губи усміхнені.';
const _j = 'j: м\'яке «дз», майже «дзь», без видиху.';

const groups = <WordGroup>[
  WordGroup('hello', 'Привітання', [
    Word(
      'nihao',
      '你好',
      'nǐ hǎo',
      'привіт, добрий день',
      '王明，你好！',
      'wáng míng nǐ hǎo',
      'Привіт, Ван Міне!',
      literal: 'Ван Мін, ти добре',
      tip: 'Два треті тони поруч: перший звучить як другий, ní hǎo.',
    ),
    Word(
      'nin',
      '您',
      'nín',
      'Ви (ввічливо, до однієї людини)',
      '您好！',
      'nín hǎo',
      'Добрий день! (ввічливо)',
      literal: 'Ви добре',
      tip: 'Кажи старшим, учителю, незнайомим.',
    ),
    Word(
      'xiexie',
      '谢谢',
      'xiè xie',
      'дякую',
      '谢谢您！',
      'xiè xie nín',
      'Дякую Вам!',
      literal: 'дякувати Ви',
      tip: _x,
    ),
    Word(
      'bukeqi',
      '不客气',
      'bú kè qi',
      'немає за що',
      '不客气，再见！',
      'bú kè qi zài jiàn',
      'Немає за що, до побачення!',
      literal: 'не церемонитися, до побачення',
      tip: _q,
    ),
    Word(
      'duibuqi',
      '对不起',
      'duì bu qǐ',
      'вибач, перепрошую',
      '对不起，老师。',
      'duì bu qǐ lǎo shī',
      'Вибачте, учителю.',
      literal: 'вибачте, учитель',
    ),
    Word(
      'meiguanxi',
      '没关系',
      'méi guān xi',
      'нічого страшного',
      '没关系，谢谢你！',
      'méi guān xi xiè xie nǐ',
      'Нічого страшного, дякую тобі!',
      literal: 'немає зв\'язку, дякувати ти',
      tip: 'Відповідь на 对不起, а не на 谢谢.',
    ),
    Word(
      'zaijian',
      '再见',
      'zài jiàn',
      'до побачення',
      '妈妈，再见！',
      'mā ma zài jiàn',
      'Мамо, бувай!',
      literal: 'мама, знову побачити',
      tip: _j,
    ),
  ]),
  WordGroup('people', 'Я, ти, він', [
    Word(
      'wo',
      '我',
      'wǒ',
      'я',
      '我是学生。',
      'wǒ shì xué sheng',
      'Я студент.',
      literal: 'я є студент',
      tip: 'Не змінюється: я, мене, мені — усе 我.',
    ),
    Word(
      'ni',
      '你',
      'nǐ',
      'ти',
      '你是谁？',
      'nǐ shì shéi',
      'Ти хто?',
      literal: 'ти є хто',
    ),
    Word(
      'ta_he',
      '他',
      'tā',
      'він',
      '他是老师。',
      'tā shì lǎo shī',
      'Він учитель.',
      literal: 'він є учитель',
      tip: '他 (він) і 她 (вона) звучать однаково, різниця лише на письмі.',
    ),
    Word(
      'ta_she',
      '她',
      'tā',
      'вона',
      '她是我妈妈。',
      'tā shì wǒ mā ma',
      'Вона моя мама.',
      literal: 'вона є я мама',
    ),
    Word(
      'women',
      '我们',
      'wǒ men',
      'ми',
      '我们是朋友。',
      'wǒ men shì péng you',
      'Ми друзі.',
      literal: 'ми є друг',
      tip: '们 робить множину: 你们 — ви, 他们 — вони.',
    ),
    Word(
      'nimen',
      '你们',
      'nǐ men',
      'ви (кілька людей)',
      '你们好！',
      'nǐ men hǎo',
      'Привіт усім!',
      literal: 'ви добре',
    ),
    Word(
      'shi_be',
      '是',
      'shì',
      'є, бути',
      '我是乌克兰人。',
      'wǒ shì wū kè lán rén',
      'Я українець / українка.',
      literal: 'я є Україна людина',
      tip: _sh,
    ),
  ]),
  WordGroup('who', 'Знайомство', [
    Word(
      'ren',
      '人',
      'rén',
      'людина',
      '他是中国人。',
      'tā shì zhōng guó rén',
      'Він китаєць.',
      literal: 'він є Китай людина',
      tip: 'r: язик як для «ж», але без дзижчання.',
    ),
    Word(
      'zhongguo',
      '中国',
      'zhōng guó',
      'Китай',
      '我爱中国。',
      'wǒ ài zhōng guó',
      'Я люблю Китай.',
      literal: 'я любити Китай',
      tip: _zh,
    ),
    Word(
      'laoshi',
      '老师',
      'lǎo shī',
      'учитель, учителька',
      '她是我的老师。',
      'tā shì wǒ de lǎo shī',
      'Вона моя вчителька.',
      literal: 'вона є мій учитель',
      tip: _sh,
    ),
    Word(
      'xuesheng',
      '学生',
      'xué sheng',
      'учень, студент',
      '我不是学生。',
      'wǒ bú shì xué sheng',
      'Я не студент.',
      literal: 'я не є студент',
      tip: _x,
    ),
    Word(
      'pengyou',
      '朋友',
      'péng you',
      'друг, подруга',
      '他是我朋友。',
      'tā shì wǒ péng you',
      'Він мій друг.',
      literal: 'він є я друг',
      tip: _p,
    ),
    Word(
      'jiao',
      '叫',
      'jiào',
      'зватися, кликати',
      '我叫安娜。',
      'wǒ jiào ān nà',
      'Мене звати Анна.',
      literal: 'я зватися Анна',
      tip: _j,
    ),
    Word(
      'mingzi',
      '名字',
      'míng zi',
      'ім\'я',
      '你叫什么名字？',
      'nǐ jiào shén me míng zi',
      'Як тебе звати?',
      literal: 'ти зватися яке ім\'я',
    ),
    Word(
      'shenme',
      '什么',
      'shén me',
      'що, який',
      '这是什么？',
      'zhè shì shén me',
      'Що це?',
      literal: 'це є що',
      tip: 'Пишемо shénme, вимовляємо «шенма».',
    ),
  ]),
  WordGroup('numbers', 'Числа 1–10', [
    Word(
      'yi',
      '一',
      'yī',
      'один',
      '我有一个哥哥。',
      'wǒ yǒu yí gè gē ge',
      'У мене є один старший брат.',
      literal: 'я мати один (штука) старший брат',
      tip: 'Перед 4-м тоном звучить yí, перед іншими yì.',
    ),
    Word(
      'er',
      '二',
      'èr',
      'два',
      '今天二月二号。',
      'jīn tiān èr yuè èr hào',
      'Сьогодні друге лютого.',
      literal: 'сьогодні два місяць два число',
      tip: 'Для рахунку. «Два яблука» — вже 两个苹果.',
    ),
    Word(
      'san',
      '三',
      'sān',
      'три',
      '我有三个朋友。',
      'wǒ yǒu sān gè péng you',
      'У мене троє друзів.',
      literal: 'я мати три (штука) друг',
    ),
    Word(
      'si',
      '四',
      'sì',
      'чотири',
      '我家有四个人。',
      'wǒ jiā yǒu sì gè rén',
      'У моїй родині четверо.',
      literal: 'я дім мати чотири (штука) людина',
      tip: 'Не сплутай: sì (4, рівне «с») і shí (10, тверде «ш»).',
    ),
    Word(
      'wu',
      '五',
      'wǔ',
      'п\'ять',
      '他有五个苹果。',
      'tā yǒu wǔ gè píng guǒ',
      'У нього п\'ять яблук.',
      literal: 'він мати п\'ять (штука) яблуко',
    ),
    Word(
      'liu',
      '六',
      'liù',
      'шість',
      '现在六点。',
      'xiàn zài liù diǎn',
      'Зараз шоста година.',
      literal: 'зараз шість година',
    ),
    Word(
      'qi',
      '七',
      'qī',
      'сім',
      '我七点去学校。',
      'wǒ qī diǎn qù xué xiào',
      'О сьомій я йду до школи.',
      literal: 'я сім година йти школа',
      tip: _q,
    ),
    Word(
      'ba',
      '八',
      'bā',
      'вісім',
      '八个学生。',
      'bā gè xué sheng',
      'Восьмеро учнів.',
      literal: 'вісім (штука) учень',
    ),
    Word(
      'jiu',
      '九',
      'jiǔ',
      'дев\'ять',
      '现在九点。',
      'xiàn zài jiǔ diǎn',
      'Зараз дев\'ята година.',
      literal: 'зараз дев\'ять година',
      tip: _j,
    ),
    Word(
      'shi',
      '十',
      'shí',
      'десять',
      '我有十个苹果。',
      'wǒ yǒu shí gè píng guǒ',
      'У мене десять яблук.',
      literal: 'я мати десять (штука) яблуко',
      tip: _sh,
    ),
  ]),
  WordGroup('family', 'Сім\'я', [
    Word(
      'baba',
      '爸爸',
      'bà ba',
      'тато',
      '我爸爸是老师。',
      'wǒ bà ba shì lǎo shī',
      'Мій тато вчитель.',
      literal: 'я тато є учитель',
      tip: 'Другий склад легкий: короткий і без свого тону.',
    ),
    Word(
      'mama',
      '妈妈',
      'mā ma',
      'мама',
      '妈妈喝茶。',
      'mā ma hē chá',
      'Мама п\'є чай.',
      literal: 'мама пити чай',
    ),
    Word(
      'gege',
      '哥哥',
      'gē ge',
      'старший брат',
      '哥哥不喝茶。',
      'gē ge bù hē chá',
      'Старший брат не п\'є чаю.',
      literal: 'старший брат не пити чай',
      tip: 'Молодший брат — інше слово: 弟弟.',
    ),
    Word(
      'jiejie',
      '姐姐',
      'jiě jie',
      'старша сестра',
      '姐姐在家。',
      'jiě jie zài jiā',
      'Старша сестра вдома.',
      literal: 'старша сестра бути дім',
      tip: _j,
    ),
    Word(
      'jia',
      '家',
      'jiā',
      'дім, родина',
      '我回家。',
      'wǒ huí jiā',
      'Я йду додому.',
      literal: 'я повертатися дім',
      tip: _j,
    ),
    Word(
      'you',
      '有',
      'yǒu',
      'мати, є',
      '你有姐姐吗？',
      'nǐ yǒu jiě jie ma',
      'У тебе є старша сестра?',
      literal: 'ти мати старша сестра (питання)',
    ),
    Word(
      'meiyou',
      '没有',
      'méi yǒu',
      'не мати, немає',
      '我没有哥哥。',
      'wǒ méi yǒu gē ge',
      'У мене немає старшого брата.',
      literal: 'я не мати старший брат',
      tip: 'Ніколи не 不有, лише 没有.',
    ),
  ]),
  WordGroup('food', 'Їжа і напої', [
    Word(
      'shui',
      '水',
      'shuǐ',
      'вода',
      '我喝水。',
      'wǒ hē shuǐ',
      'Я п\'ю воду.',
      literal: 'я пити вода',
      tip: _sh,
    ),
    Word(
      'cha',
      '茶',
      'chá',
      'чай',
      '你喝茶吗？',
      'nǐ hē chá ma',
      'Ти п\'єш чай?',
      literal: 'ти пити чай (питання)',
      tip: _ch,
    ),
    Word(
      'mifan',
      '米饭',
      'mǐ fàn',
      'рис (варений)',
      '爸爸吃米饭。',
      'bà ba chī mǐ fàn',
      'Тато їсть рис.',
      literal: 'тато їсти рис',
    ),
    Word(
      'pingguo',
      '苹果',
      'píng guǒ',
      'яблуко',
      '我想吃苹果。',
      'wǒ xiǎng chī píng guǒ',
      'Я хочу з\'їсти яблуко.',
      literal: 'я хотіти їсти яблуко',
      tip: _p,
    ),
    Word(
      'chi',
      '吃',
      'chī',
      'їсти',
      '他们吃什么？',
      'tā men chī shén me',
      'Що вони їдять?',
      literal: 'вони їсти що',
      tip: _ch,
    ),
    Word(
      'he',
      '喝',
      'hē',
      'пити',
      '你想喝什么？',
      'nǐ xiǎng hē shén me',
      'Що ти хочеш випити?',
      literal: 'ти хотіти пити що',
      tip: _h,
    ),
    Word(
      'xiang',
      '想',
      'xiǎng',
      'хотіти (щось зробити)',
      '我想喝水。',
      'wǒ xiǎng hē shuǐ',
      'Я хочу попити води.',
      literal: 'я хотіти пити вода',
      tip: _x,
    ),
  ]),
  WordGroup('day', 'Сьогодні й завтра', [
    Word(
      'jintian',
      '今天',
      'jīn tiān',
      'сьогодні',
      '我今天在家。',
      'wǒ jīn tiān zài jiā',
      'Я сьогодні вдома.',
      literal: 'я сьогодні бути дім',
      tip: _j,
    ),
    Word(
      'mingtian',
      '明天',
      'míng tiān',
      'завтра',
      '明天见！',
      'míng tiān jiàn',
      'До завтра!',
      literal: 'завтра побачити',
    ),
    Word(
      'qu',
      '去',
      'qù',
      'йти, їхати (туди)',
      '我想去中国。',
      'wǒ xiǎng qù zhōng guó',
      'Я хочу поїхати до Китаю.',
      literal: 'я хотіти їхати Китай',
      tip: 'Після q пишемо u, а кажемо ü: губи як для «у», язик як для «і».',
    ),
    Word(
      'xuexiao',
      '学校',
      'xué xiào',
      'школа',
      '他明天不去学校。',
      'tā míng tiān bú qù xué xiào',
      'Він завтра не йде до школи.',
      literal: 'він завтра не йти школа',
      tip: _x,
    ),
  ]),
];
