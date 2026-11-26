import 'dart:typed_data';

import 'package:flutter/material.dart';

/// An image from the server ([url]) or held in memory ([bytes]).
class PhotoSource {
  const PhotoSource({this.url, this.bytes});
  final String? url;
  final Uint8List? bytes;

  ImageProvider get provider => bytes != null ? MemoryImage(bytes!) : NetworkImage(url!);
}

/// Full-screen viewer: swipe between photos, pinch or double-tap to zoom.
Future<void> openPhotoViewer(BuildContext context, List<PhotoSource> photos, {int initial = 0, String label = 'Photo'}) =>
    Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, _, _) => _PhotoViewer(photos: photos, initial: initial, label: label),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ));

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.photos, required this.initial, required this.label});
  final List<PhotoSource> photos;
  final int initial;
  final String label;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            PageView.builder(
              controller: _pages,
              itemCount: widget.photos.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => _Zoomable(photo: widget.photos[i], label: '${widget.label} ${i + 1}'),
            ),
            SafeArea(
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Spacer(),
                  if (widget.photos.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Text('${_index + 1} / ${widget.photos.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _Zoomable extends StatefulWidget {
  const _Zoomable({required this.photo, required this.label});
  final PhotoSource photo;
  final String label;

  @override
  State<_Zoomable> createState() => _ZoomableState();
}

class _ZoomableState extends State<_Zoomable> {
  final _transform = TransformationController();
  TapDownDetails? _tap;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_transform.value.getMaxScaleOnAxis() > 1.01) {
      _transform.value = Matrix4.identity();
    } else {
      final p = _tap?.localPosition ?? Offset.zero;
      _transform.value = Matrix4.identity()
        ..translateByDouble(-p.dx * 1.5, -p.dy * 1.5, 0, 1)
        ..scaleByDouble(2.5, 2.5, 1, 1);
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onDoubleTapDown: (d) => _tap = d,
        onDoubleTap: _toggleZoom,
        child: InteractiveViewer(
          transformationController: _transform,
          minScale: 1,
          maxScale: 5,
          child: Center(
            child: Image(
              image: widget.photo.provider,
              fit: BoxFit.contain,
              semanticLabel: widget.label,
              errorBuilder: (_, _, _) => const Text('Couldn’t load this photo.', style: TextStyle(color: Colors.white70)),
            ),
          ),
        ),
      );
}
