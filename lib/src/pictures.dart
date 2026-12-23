/// Картинки до груп слів: assets/images/(id групи).webp.
library;

/// Група → група, чию картинку показувати, поки немає своєї.
const pictureOf = <String, String>{
  'hello': 'polite',
  'people': 'verbs',
  'who': 'questions',
  'day': 'time',
  'how': 'describe',
  'where': 'city',
  'clock': 'time',
  'date': 'time',
  'shop': 'money',
  'study': 'education',
  'around': 'food2',
  'daily': 'actions',
  'meals': 'breakfast',
  'room': 'home2',
  'trip': 'travel',
  'talk': 'animals',
  'fun': 'clothes',
  'partday': 'work3',
  'these': 'colours',
  'health': 'health2',
  'schools': 'feelings2',
  'doing': 'discussion',
  'town': 'travel2',
  'colour': 'clothes',
  'drinks': 'cafe',
  'bodyh': 'body',
  'kin': 'feelings2',
  'side': 'city',
  'roads': 'travel2',
  'motion': 'home2',
  'sport': 'actions',
  'class': 'education',
  'help': 'work3',
  'often': 'time',
  'link': 'discussion',
  'world': 'weather',
  'body3': 'health2',
  'kitchen': 'food2',
  'house3': 'home2',
  'wear': 'clothes',
  'nature3': 'weather',
  'compass': 'city',
  'trip3': 'travel2',
  'people3': 'verbs',
  'feel': 'animals',
  'school3': 'education',
  'office': 'work3',
  'links3': 'discussion',
  'timing': 'time',
  'degree': 'money',
  'handle': 'home2',
  'mind': 'questions',
  'events3': 'actions',
  'society': 'city',
  'sorts': 'travel',
  'dayto': 'cafe',
  'feel4': 'feelings2',
  'char4': 'describe',
  'study4': 'education',
  'job4': 'work3',
  'trip4': 'travel2',
  'shop4': 'money',
  'food4': 'food2',
  'home4': 'home2',
  'links4': 'questions',
};

/// Id картинок, які пробувати по черзі: своя, потім за [pictureOf].
List<String> pictureIds(String groupId) {
  final ids = [groupId];
  var next = pictureOf[groupId];
  while (next != null && !ids.contains(next)) {
    ids.add(next);
    next = pictureOf[next];
  }
  return ids;
}
