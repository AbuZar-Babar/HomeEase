import 'package:flutter/material.dart';

import '../services/hardware_interoperability.dart';

/// Displays a private attachment with a short-lived URL.
class PrivateAttachmentImage extends StatefulWidget {
  const PrivateAttachmentImage({
    required this.reference,
    required this.placeholder,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    super.key,
  });

  final String reference;
  final Widget placeholder;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  State<PrivateAttachmentImage> createState() => _PrivateAttachmentImageState();
}

class _PrivateAttachmentImageState extends State<PrivateAttachmentImage> {
  late Future<String?> _url =
      HardwareInteroperability.resolvePrivatePhoto(widget.reference);

  @override
  void didUpdateWidget(PrivateAttachmentImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reference != oldWidget.reference) {
      _url = HardwareInteroperability.resolvePrivatePhoto(widget.reference);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      key: ValueKey(widget.reference),
      future: _url,
      builder: (context, snapshot) {
        final url = snapshot.data;
        if (url == null) return widget.placeholder;

        return Image.network(
          url,
          fit: widget.fit,
          width: widget.width,
          height: widget.height,
          errorBuilder: (_, __, ___) => widget.placeholder,
        );
      },
    );
  }
}
