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
