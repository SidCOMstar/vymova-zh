import 'package:material_ui/material_ui.dart';

import 'pictures.dart';

/// Картинка до групи слів: своя або схожої групи (див. pictures.dart).
/// Поки жодної немає, місце лишається порожнім.
class GroupPicture extends StatelessWidget {
  const GroupPicture({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context) => _picture(pictureIds(groupId));
}

/// Пробує картинки [ids] по черзі (.webp, потім .png і .jpg).
Widget _picture(List<String> ids) {
  if (ids.isEmpty) return const SizedBox();
  final id = ids.first;
  Widget tryExt(List<String> exts) {
    if (exts.isEmpty) return _picture(ids.sublist(1));
    return Image.asset(
      'assets/images/$id.${exts.first}',
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => tryExt(exts.sublist(1)),
    );
  }

  return tryExt(const ['webp', 'png', 'jpg']);
}
