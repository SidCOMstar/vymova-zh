/// Картинки до груп слів: assets/images/(id групи).webp.
library;

/// Група → група, чию картинку показувати, поки немає своєї.
const pictureOf = <String, String>{
  'hello': 'polite',
  'people': 'travel',
  'who': 'questions',
  'day': 'time',
  'how': 'describe',
  'where': 'city',
  'clock': 'time',
  'date': 'weather',
  'shop': 'money',
  'study': 'education',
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
