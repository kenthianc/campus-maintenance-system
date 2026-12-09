import 'dart:convert';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class RequestDraftStore {
  RequestDraftStore({
    required int accountId,
    required String apiBase,
    Future<Directory> Function() supportDirectory =
        getApplicationSupportDirectory,
  }) : _directory = supportDirectory().then(
         (root) => Directory(
           '${root.path}/request-drafts/${base64Url.encode(utf8.encode(apiBase))}/$accountId',
         ),
       );

  final Future<Directory> _directory;
  Future<void> _writes = Future.value();

  Future<Map<String, dynamic>?> load() async {
    await _writes;
    final directory = await _directory;
    final draft = File('${directory.path}/draft.json');
    if (!await draft.exists()) return null;
    return jsonDecode(await draft.readAsString()) as Map<String, dynamic>;
  }

  Future<void> save(Map<String, dynamic> data) {
    final content = jsonEncode(data);
    final write = _writes.then((_) async {
      final directory = await (await _directory).create(recursive: true);
      final temporary = File('${directory.path}/draft.tmp');
      await temporary.writeAsString(content, flush: true);
      await temporary.rename('${directory.path}/draft.json');
    });
    _writes = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return write;
  }

  Future<File> photo(String name) async {
    if (!RegExp(r'^[0-9a-f-]{36}\.(jpg|png)$').hasMatch(name)) {
      throw const FormatException('The saved photo is unavailable.');
    }
    final directory = await _directory;
    return File('${directory.path}/$name');
  }

  Future<File> savePhoto(XFile selected) async {
    const maxBytes = 5 * 1024 * 1024;
    final length = await selected.length();
    if (length > maxBytes) {
      throw const FormatException('Choose a photo smaller than 5 MB.');
    }
    if (length < 8) throw const FormatException('Choose a JPEG or PNG photo.');
    final header = await selected.openRead(0, 8).first;
    final String extension;
    if (header[0] == 0xff && header[1] == 0xd8 && header[2] == 0xff) {
      extension = 'jpg';
    } else if (base64Encode(header) == 'iVBORw0KGgo=') {
      extension = 'png';
    } else {
      throw const FormatException('Choose a JPEG or PNG photo.');
    }
    await (await _directory).create(recursive: true);
    final destination = await photo('${const Uuid().v4()}.$extension');
    await selected.saveTo(destination.path);
    return destination;
  }

  Future<void> clear() async {
    await _writes;
    final directory = await _directory;
    final draft = File('${directory.path}/draft.json');
    if (await draft.exists()) await draft.delete();
  }
}
