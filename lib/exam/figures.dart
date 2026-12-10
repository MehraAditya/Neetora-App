import 'dart:typed_data';

/// Figures of the mock papers on this phone, by image id. A mock is sat in airplane mode, so
/// its figures are downloaded with the paper and shown from here instead of the internet.
class Figures {
  static final Map<String, Uint8List> _byId = {};
  static final _idInUrl = RegExp(r'/api/images/([a-z0-9]{10,40})$');

  static void addAll(Map<String, Uint8List> images) => _byId.addAll(images);

  /// The downloaded figure behind an image address (`…/api/images/<id>`), if this phone has it.
  static Uint8List? forUrl(String? url) {
    final id = url == null ? null : _idInUrl.firstMatch(url)?.group(1);
    return id == null ? null : _byId[id];
  }
}
