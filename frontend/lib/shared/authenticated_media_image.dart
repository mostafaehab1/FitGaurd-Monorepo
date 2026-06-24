import 'package:fit_guard_app/Core/constants/api_endpoints.dart';
import 'package:fit_guard_app/Core/utils/pref_helpers.dart';
import 'package:flutter/material.dart';

class AuthenticatedMediaImage extends StatefulWidget {
  final String? mediaId;
  final String? url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;

  const AuthenticatedMediaImage({
    super.key,
    this.mediaId,
    this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius = BorderRadius.zero,
  });

  @override
  State<AuthenticatedMediaImage> createState() =>
      _AuthenticatedMediaImageState();
}

class _AuthenticatedMediaImageState extends State<AuthenticatedMediaImage> {
  late final Future<String?> _token = PrefHelper.getToken();

  String? get _source {
    final directUrl = widget.url?.trim() ?? '';
    if (directUrl.startsWith('http://') || directUrl.startsWith('https://')) {
      return directUrl;
    }
    final explicitId = widget.mediaId?.trim() ?? '';
    final id = explicitId.isNotEmpty ? explicitId : directUrl;
    return id.isEmpty ? null : '${ApiEndpoints.baseUrl}media/$id';
  }

  @override
  Widget build(BuildContext context) {
    final source = _source;
    if (source == null) return _placeholder();
    return FutureBuilder<String?>(
      future: _token,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _placeholder();
        }
        return ClipRRect(
          borderRadius: widget.borderRadius,
          child: Image.network(
            source,
            headers: {
              if ((snapshot.data ?? '').isNotEmpty)
                'Authorization': 'Bearer ${snapshot.data}',
            },
            width: widget.width,
            height: widget.height,
            fit: widget.fit,
            frameBuilder: (context, child, frame, syncLoaded) =>
                syncLoaded || frame != null ? child : _placeholder(),
            errorBuilder: (_, __, ___) => _placeholder(),
          ),
        );
      },
    );
  }

  Widget _placeholder() => SizedBox(
    width: widget.width,
    height: widget.height,
    child: const ColoredBox(
      color: Color(0xFFE5E7EB),
      child: Center(child: Icon(Icons.image_not_supported_outlined)),
    ),
  );
}
