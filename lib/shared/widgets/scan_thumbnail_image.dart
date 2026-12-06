import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_constants.dart';

String? normalizeLocalPath(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  if (raw.startsWith('http://') || raw.startsWith('https://')) return null;
  var p = raw.trim();
  try {
    final uri = Uri.tryParse(p);
    if (uri != null && uri.scheme == 'file') {
      p = uri.toFilePath();
    }
  } catch (_) {}
  p = p.replaceFirst(RegExp(r'^file://'), '');
  if (Platform.isWindows && p.startsWith('/') && p.length > 2 && p[2] == ':') {
    p = p.substring(1);
  }
  return p;
}

class ScanThumbnailImage extends StatefulWidget {
  final String? imageUrl;
  final DateTime? createdAt;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? fallback;
  final IconData defaultIcon;

  const ScanThumbnailImage({
    super.key,
    this.imageUrl,
    this.createdAt,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.fallback,
    this.defaultIcon = Icons.photo_camera_rounded,
  });

  @override
  State<ScanThumbnailImage> createState() => _ScanThumbnailImageState();
}

class _ScanThumbnailImageState extends State<ScanThumbnailImage> {
  File? _resolvedFile;
  String? _signedUrl;
  bool _isCheckingDisk = false;
  bool _triedSignedUrl = false;

  @override
  void initState() {
    super.initState();
    _checkInitial();
  }

  void _checkInitial() {
    final direct = _checkDirectFile(widget.imageUrl);
    if (direct != null) {
      _resolvedFile = direct;
    }
    _tryResolveImage();
  }

  @override
  void didUpdateWidget(ScanThumbnailImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl || oldWidget.createdAt != widget.createdAt) {
      _signedUrl = null;
      _triedSignedUrl = false;
      final direct = _checkDirectFile(widget.imageUrl);
      if (direct != null) {
        _resolvedFile = direct;
      }
      _tryResolveImage();
    }
  }

  String _resolveRemoteUrl(String rawUrl) {
    if (_signedUrl != null) return _signedUrl!;
    const publicPrefix = '/storage/v1/object/public/';
    if (rawUrl.contains(publicPrefix) && _authHeadersFor(rawUrl) != null) {
      return rawUrl.replaceFirst(publicPrefix, '/storage/v1/object/authenticated/');
    }
    return rawUrl;
  }

  String _stableCacheKey(String rawUrl) {
    final q = rawUrl.indexOf('?');
    return q == -1 ? rawUrl : rawUrl.substring(0, q);
  }

  Map<String, String>? _authHeadersFor(String url) {
    if (!url.contains('/storage/v1/object/')) return null;
    try {
      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      if (token != null && token.isNotEmpty) {
        return {
          'Authorization': 'Bearer $token',
          'apikey': AppConstants.supabaseAnonKey,
        };
      }
    } catch (_) {}
    return null;
  }

  Future<void> _tryCreateSignedUrl(String rawUrl) async {
    if (_triedSignedUrl) return;
    _triedSignedUrl = true;
    const marker = '/${AppConstants.scanImagesBucket}/';
    final idx = rawUrl.indexOf(marker);
    if (idx == -1) return;
    var objectPath = rawUrl.substring(idx + marker.length);
    final queryIdx = objectPath.indexOf('?');
    if (queryIdx != -1) {
      objectPath = objectPath.substring(0, queryIdx);
    }
    if (objectPath.isEmpty) return;

    try {
      final signed = await Supabase.instance.client.storage
          .from(AppConstants.scanImagesBucket)
          .createSignedUrl(objectPath, 3600);
      if (mounted && signed.isNotEmpty) {
        setState(() => _signedUrl = signed);
      }
    } catch (_) {}
  }

  File? _checkDirectFile(String? raw) {
    final clean = normalizeLocalPath(raw);
    if (clean != null && clean.isNotEmpty) {
      try {
        final f = File(clean);
        if (f.existsSync()) return f;
      } catch (_) {}
    }
    return null;
  }

  Future<void> _tryResolveImage() async {
    final raw = widget.imageUrl;
    if (raw != null && (raw.startsWith('http://') || raw.startsWith('https://'))) {
      return;
    }
    final direct = _checkDirectFile(raw);
    if (direct != null) {
      if (mounted && _resolvedFile?.path != direct.path) {
        setState(() => _resolvedFile = direct);
      }
      return;
    }

    if (_isCheckingDisk) return;
    _isCheckingDisk = true;

    try {
      final found = await resolveScanFile(widget.imageUrl, widget.createdAt);
      if (mounted && found != null) {
        setState(() {
          _resolvedFile = found;
        });
      }
    } catch (_) {
      // Ignored
    } finally {
      _isCheckingDisk = false;
    }
  }

  Widget _buildPlaceholder() {
    return widget.fallback ??
        Center(
          child: Icon(
            widget.defaultIcon,
            color: const Color(0xFF2D6A4F),
            size: (widget.width != null && widget.width!.isFinite)
                ? (widget.width! * 0.48).clamp(16.0, 36.0)
                : 24.0,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final direct = _checkDirectFile(widget.imageUrl);
    final activeFile = direct ?? _resolvedFile;

    final int? memW = (widget.width != null && widget.width!.isFinite)
        ? (widget.width! * 2).round().clamp(64, 1024)
        : null;
    final int? memH = (widget.height != null && widget.height!.isFinite)
        ? (widget.height! * 2).round().clamp(64, 1024)
        : null;

    Widget content;
    if (activeFile != null && activeFile.existsSync()) {
      content = Image.file(
        activeFile,
        width: widget.width,
        height: widget.height,
        cacheWidth: memW,
        cacheHeight: memH,
        fit: widget.fit,
        errorBuilder: (_, __, ___) => _buildPlaceholder(),
      );
    } else if (widget.imageUrl != null &&
        widget.imageUrl!.isNotEmpty &&
        widget.imageUrl!.startsWith('http')) {
      final remoteUrl = _resolveRemoteUrl(widget.imageUrl!);
      content = CachedNetworkImage(
        imageUrl: remoteUrl,
        cacheKey: _stableCacheKey(widget.imageUrl!),
        httpHeaders: _signedUrl == null ? _authHeadersFor(remoteUrl) : null,
        width: widget.width,
        height: widget.height,
        memCacheWidth: memW,
        memCacheHeight: memH,
        fit: widget.fit,
        placeholder: (_, __) => Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: const Color(0xFF2D6A4F).withValues(alpha: 0.6),
            ),
          ),
        ),
        errorWidget: (_, __, ___) {
          if (_resolvedFile != null && _resolvedFile!.existsSync()) {
            return Image.file(
              _resolvedFile!,
              width: widget.width,
              height: widget.height,
              cacheWidth: memW,
              cacheHeight: memH,
              fit: widget.fit,
              errorBuilder: (_, __, ___) => _buildPlaceholder(),
            );
          }
          if (!_triedSignedUrl) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _tryCreateSignedUrl(widget.imageUrl!);
            });
          }
          return _buildPlaceholder();
        },
      );
    } else {
      content = _buildPlaceholder();
    }

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: Container(
          width: widget.width,
          height: widget.height,
          color: const Color(0xFFE8F5E9),
          child: content,
        ),
      );
    }

    return Container(
      width: widget.width,
      height: widget.height,
      color: const Color(0xFFE8F5E9),
      child: content,
    );
  }
}

/// Helper method to locate a scan image on device storage
Future<File?> resolveScanFile(String? rawPath, DateTime? createdAt) async {
  try {
    // 1. Direct path check
    final direct = normalizeLocalPath(rawPath);
    if (direct != null && direct.isNotEmpty) {
      final f = File(direct);
      if (f.existsSync()) return f;
    }

    // Extract filename if available
    String? targetFilename;
    if (rawPath != null && rawPath.isNotEmpty) {
      if (rawPath.startsWith('http')) {
        try {
          final uri = Uri.tryParse(rawPath);
          if (uri != null && uri.pathSegments.isNotEmpty) {
            targetFilename = uri.pathSegments.last;
          }
        } catch (_) {}
      } else {
        final clean = normalizeLocalPath(rawPath) ?? rawPath;
        final parts = clean.split(RegExp(r'[/\\]'));
        if (parts.isNotEmpty) targetFilename = parts.last;
      }
    }

    final appDir = await getApplicationDocumentsDirectory();
    final tempDir = await getTemporaryDirectory();

    if (targetFilename != null && targetFilename.isNotEmpty) {
      final inScans = File('${appDir.path}/scans/$targetFilename');
      if (inScans.existsSync()) return inScans;

      final inRoot = File('${appDir.path}/$targetFilename');
      if (inRoot.existsSync()) return inRoot;

      final inTempScans = File('${tempDir.path}/scans/$targetFilename');
      if (inTempScans.existsSync()) return inTempScans;

      final inTemp = File('${tempDir.path}/$targetFilename');
      if (inTemp.existsSync()) return inTemp;
    }

    // 2. Scan candidate directories
    final candidateDirs = [
      Directory('${appDir.path}/scans'),
      Directory('${tempDir.path}/scans'),
      appDir,
      tempDir,
    ];

    final files = <File>[];
    for (final dir in candidateDirs) {
      if (dir.existsSync()) {
        try {
          files.addAll(
            dir
                .listSync()
                .whereType<File>()
                .where((f) =>
                    f.path.toLowerCase().endsWith('.jpg') ||
                    f.path.toLowerCase().endsWith('.jpeg') ||
                    f.path.toLowerCase().endsWith('.png')),
          );
        } catch (_) {}
      }
    }

    if (files.isEmpty) return null;

    // Check if any file matches targetFilename
    if (targetFilename != null && targetFilename.isNotEmpty) {
      final cleanTarget = targetFilename.toLowerCase();
      for (final f in files) {
        final fname = f.path.split(RegExp(r'[/\\]')).last.toLowerCase();
        if (fname == cleanTarget || fname.contains(cleanTarget)) {
          return f;
        }
      }
    }

    if (createdAt != null) {
      final targetMs = createdAt.millisecondsSinceEpoch;
      File? bestMatch;
      int minDiff = 86400000; // 24 hours max threshold

      for (final f in files) {
        final name = f.path.split(RegExp(r'[/\\]')).last;
        final match = RegExp(r'scan_(\d+)').firstMatch(name);
        int fileMs = 0;
        if (match != null) {
          fileMs = int.tryParse(match.group(1) ?? '') ?? 0;
        } else {
          try {
            fileMs = f.lastModifiedSync().millisecondsSinceEpoch;
          } catch (_) {}
        }

        if (fileMs > 0) {
          final diff = (fileMs - targetMs).abs();
          if (diff < minDiff) {
            minDiff = diff;
            bestMatch = f;
          }
        }
      }

      if (bestMatch != null) return bestMatch;
    }

    // Default to the most recent scan image on disk
    files.sort((a, b) {
      try {
        return b.lastModifiedSync().compareTo(a.lastModifiedSync());
      } catch (_) {
        return 0;
      }
    });
    return files.first;
  } catch (_) {
    return null;
  }
}
