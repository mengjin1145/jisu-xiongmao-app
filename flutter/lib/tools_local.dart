import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:image_gallery_saver/image_gallery_saver.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;

/// 图片/实况素材保存失败时抛出，携带可读原因。
class MediaSaveException implements Exception {
  MediaSaveException(this.message);
  final String message;
  @override
  String toString() => message;
}

const _galleryUa =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 16_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.6 Mobile/15E148 Safari/604.1';

class LocalToolResult {
  LocalToolResult(this.path, {this.message = '已保存到相册'});
  final String path;
  final String message;
}

Future<String> _tempPath(String name) async {
  final dir = await getTemporaryDirectory();
  final out = Directory('${dir.path}/jsx_tools');
  if (!out.existsSync()) out.createSync(recursive: true);
  return '${out.path}/$name';
}

Future<img.Image> _decode(String path) async {
  final bytes = await File(path).readAsBytes();
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw Exception('无法读取图片');
  return img.bakeOrientation(decoded);
}

/// 读取图片像素宽高；失败返回 null。
Future<({int width, int height})?> imagePixelSize(String path) async {
  try {
    final bytes = await File(path).readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final baked = img.bakeOrientation(decoded);
    return (width: baked.width, height: baked.height);
  } catch (_) {
    return null;
  }
}

Future<void> _saveToGallery(String path) async {
  final isVideo = path.toLowerCase().endsWith('.mp4') ||
      path.toLowerCase().endsWith('.mov');
  final result = isVideo
      ? await ImageGallerySaver.saveFile(path,
          name: 'jsx_${DateTime.now().millisecondsSinceEpoch}',
          isReturnPathOfIOS: true)
      : await ImageGallerySaver.saveFile(path,
          name: 'jsx_${DateTime.now().millisecondsSinceEpoch}');
  final ok = result is Map &&
      (result['isSuccess'] == true ||
          result['isSuccess'] == 1 ||
          result['filePath'] != null);
  if (!ok) {
    throw MediaSaveException('保存到相册失败，请在系统设置中允许「极速喵」访问照片');
  }
}

Future<LocalToolResult> _saveBytes(Uint8List bytes, String filename,
    {bool saveGallery = true, String message = '已保存到相册'}) async {
  final path = await _tempPath(filename);
  await File(path).writeAsBytes(bytes, flush: true);
  if (saveGallery) await _saveToGallery(path);
  return LocalToolResult(path, message: message);
}

/// 下载单张图片并写入相册。失败时抛 [MediaSaveException]，不再静默返回 null。
Future<String?> downloadImageToGallery(String url,
    {required int index, Map<String, String>? headers}) async {
  final response = await http.get(Uri.parse(url), headers: {
    'User-Agent': _galleryUa,
    'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
    ...?headers,
  }).timeout(const Duration(seconds: 30));
  if (response.statusCode >= 400) {
    throw MediaSaveException('图片下载失败 HTTP ${response.statusCode}');
  }
  if (response.bodyBytes.isEmpty) {
    throw MediaSaveException('图片内容为空');
  }
  final type = (response.headers['content-type'] ?? '').toLowerCase();
  final ext =
      type.contains('png') || url.toLowerCase().contains('.png') ? 'png' : 'jpg';
  final result = await _saveBytes(response.bodyBytes,
      'pic_${DateTime.now().millisecondsSinceEpoch}_$index.$ext');
  return result.path;
}

/// 实况短视频/大图：流式落盘再写相册，避免整段读进内存。
/// 失败时抛 [MediaSaveException]，让上层能区分「网络失败 / 相册权限失败」。
Future<String?> downloadMediaToGallery(String url,
    {required String prefix, Map<String, String>? headers}) async {
  final client = http.Client();
  IOSink? sink;
  try {
    final request = http.Request('GET', Uri.parse(url));
    request.headers.addAll({
      'User-Agent': _galleryUa,
      'Accept': '*/*',
      ...?headers,
    });
    final response =
        await client.send(request).timeout(const Duration(seconds: 60));
    if (response.statusCode >= 400) {
      throw MediaSaveException('素材下载失败 HTTP ${response.statusCode}');
    }
    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    final isVideo =
        contentType.contains('video') || url.toLowerCase().contains('.mp4');
    final ext = isVideo ? 'mp4' : (contentType.contains('png') ? 'png' : 'jpg');
    final path =
        await _tempPath('${prefix}_${DateTime.now().millisecondsSinceEpoch}.$ext');
    final file = File(path);
    sink = file.openWrite();
    await for (final chunk in response.stream) {
      sink.add(chunk);
    }
    await sink.flush();
    await sink.close();
    sink = null;
    if (!file.existsSync() || await file.length() == 0) {
      throw MediaSaveException('素材内容为空');
    }
    await _saveToGallery(path);
    return path;
  } finally {
    await sink?.close();
    client.close();
  }
}

Future<LocalToolResult> compressImage(String path,
    {int quality = 70, bool saveGallery = true}) async {
  final out = await _tempPath(
      'compress_${DateTime.now().millisecondsSinceEpoch}.jpg');
  final result = await FlutterImageCompress.compressAndGetFile(
    path,
    out,
    quality: quality.clamp(10, 95),
    format: CompressFormat.jpeg,
  );
  if (result == null) throw Exception('压缩失败');
  if (saveGallery) await _saveToGallery(result.path);
  return LocalToolResult(result.path,
      message: saveGallery ? '压缩完成，已保存到相册' : '预览已更新');
}

Future<LocalToolResult> convertImage(String path, String format,
    {bool saveGallery = true}) async {
  final image = await _decode(path);
  late Uint8List bytes;
  late String ext;
  switch (format) {
    case 'png':
      bytes = Uint8List.fromList(img.encodePng(image));
      ext = 'png';
    case 'webp':
      bytes = Uint8List.fromList(img.encodeJpg(image, quality: 90));
      ext = 'jpg';
    default:
      bytes = Uint8List.fromList(img.encodeJpg(image, quality: 92));
      ext = 'jpg';
  }
  return _saveBytes(
      bytes, 'convert_${DateTime.now().millisecondsSinceEpoch}.$ext',
      saveGallery: saveGallery,
      message: saveGallery ? '已保存到相册' : '预览已更新');
}

Future<LocalToolResult> resizeImage(String path,
    {int? width, int? height, bool saveGallery = true}) async {
  final image = await _decode(path);
  final w = width ?? image.width;
  final h = height ?? ((image.height * w) / image.width).round();
  final resized = img.copyResize(image,
      width: w, height: h, interpolation: img.Interpolation.linear);
  final bytes = Uint8List.fromList(img.encodeJpg(resized, quality: 92));
  return _saveBytes(
      bytes, 'resize_${DateTime.now().millisecondsSinceEpoch}.jpg',
      saveGallery: saveGallery,
      message: saveGallery ? '已保存到相册' : '预览已更新');
}

Future<LocalToolResult> rotateImage(String path, int degrees,
    {bool saveGallery = true}) async {
  final image = await _decode(path);
  final rotated = img.copyRotate(image, angle: degrees);
  final bytes = Uint8List.fromList(img.encodeJpg(rotated, quality: 92));
  return _saveBytes(
      bytes, 'rotate_${DateTime.now().millisecondsSinceEpoch}.jpg',
      saveGallery: saveGallery,
      message: saveGallery ? '已保存到相册' : '预览已更新');
}

Future<LocalToolResult> cropCenter(String path,
    {double ratio = 1, bool saveGallery = true}) async {
  final image = await _decode(path);
  var cropW = image.width;
  var cropH = (cropW / ratio).round();
  if (cropH > image.height) {
    cropH = image.height;
    cropW = (cropH * ratio).round();
  }
  final x = ((image.width - cropW) / 2).round();
  final y = ((image.height - cropH) / 2).round();
  final cropped = img.copyCrop(image, x: x, y: y, width: cropW, height: cropH);
  final bytes = Uint8List.fromList(img.encodeJpg(cropped, quality: 92));
  return _saveBytes(bytes, 'crop_${DateTime.now().millisecondsSinceEpoch}.jpg',
      saveGallery: saveGallery,
      message: saveGallery ? '已保存到相册' : '预览已更新');
}

/// [mode] single=单条 / tile=平铺；[pos] br|bl|tr|tl|c；[opacity] 0~1。
Future<LocalToolResult> watermarkImage(String path, String text,
    {String mode = 'single',
    String pos = 'br',
    double opacity = 0.7,
    bool saveGallery = true}) async {
  final image = await _decode(path);
  final mark = text.trim().isEmpty ? '极速喵' : text.trim();
  final font = img.arial24;
  final alpha = (opacity.clamp(0.15, 1.0) * 255).round();
  final shadowA = (alpha * 0.55).round().clamp(0, 255);
  final fg = img.ColorRgba8(255, 255, 255, alpha);
  final shadow = img.ColorRgba8(0, 0, 0, shadowA);
  final tw = mark.length * 14;
  const th = 24;

  void paintAt(int x, int y) {
    final px = x.clamp(0, image.width - 1);
    final py = y.clamp(0, image.height - 1);
    img.drawString(image, mark, font: font, x: px + 1, y: py + 1, color: shadow);
    img.drawString(image, mark, font: font, x: px, y: py, color: fg);
  }

  if (mode == 'tile') {
    final stepX = (tw + 48).clamp(80, 280);
    final stepY = (th + 48).clamp(60, 200);
    for (var y = -stepY; y < image.height + stepY; y += stepY) {
      for (var x = -stepX; x < image.width + stepX; x += stepX) {
        paintAt(x, y);
      }
    }
  } else {
    final point = switch (pos) {
      'bl' => (24, image.height - th - 24),
      'tr' => (image.width - tw - 24, 24),
      'tl' => (24, 24),
      'c' => (
          ((image.width - tw) / 2).round(),
          ((image.height - th) / 2).round()
        ),
      _ => (image.width - tw - 24, image.height - th - 24),
    };
    paintAt(point.$1, point.$2);
  }

  final bytes = Uint8List.fromList(img.encodeJpg(image, quality: 92));
  return _saveBytes(bytes, 'wm_${DateTime.now().millisecondsSinceEpoch}.jpg',
      saveGallery: saveGallery,
      message: saveGallery ? '已保存到相册' : '预览已更新');
}

Future<LocalToolResult> stripExif(String path,
    {bool saveGallery = true}) async {
  final image = await _decode(path);
  final bytes = Uint8List.fromList(img.encodeJpg(image, quality: 92));
  return _saveBytes(bytes, 'exif_${DateTime.now().millisecondsSinceEpoch}.jpg',
      saveGallery: saveGallery,
      message: saveGallery ? '已保存到相册' : '预览已更新');
}

Future<LocalToolResult> idPhoto(String path,
    {required int width,
    required int height,
    int bg = 0xFFFFFFFF,
    bool saveGallery = true}) async {
  final image = await _decode(path);
  final resized = img.copyResize(image,
      width: width, height: height, interpolation: img.Interpolation.linear);
  final canvas = img.Image(width: width, height: height);
  img.fill(canvas,
      color:
          img.ColorRgba8((bg >> 16) & 0xFF, (bg >> 8) & 0xFF, bg & 0xFF, 255));
  img.compositeImage(canvas, resized);
  final bytes = Uint8List.fromList(img.encodeJpg(canvas, quality: 95));
  return _saveBytes(bytes, 'id_${DateTime.now().millisecondsSinceEpoch}.jpg',
      saveGallery: saveGallery,
      message: saveGallery ? '已保存到相册' : '预览已更新');
}

Future<LocalToolResult> stitchImages(List<String> paths,
    {bool vertical = true, bool saveGallery = true}) async {
  if (paths.isEmpty) throw Exception('请先选择图片');
  final images = <img.Image>[];
  for (final p in paths) {
    images.add(await _decode(p));
  }
  if (vertical) {
    final width = images.map((e) => e.width).reduce((a, b) => a > b ? a : b);
    final height = images.fold<int>(
        0, (sum, e) => sum + ((e.height * width) / e.width).round());
    final canvas = img.Image(width: width, height: height);
    img.fill(canvas, color: img.ColorRgba8(255, 255, 255, 255));
    var y = 0;
    for (final src in images) {
      final h = ((src.height * width) / src.width).round();
      final resized = img.copyResize(src, width: width, height: h);
      img.compositeImage(canvas, resized, dstY: y);
      y += h;
    }
    final bytes = Uint8List.fromList(img.encodeJpg(canvas, quality: 90));
    return _saveBytes(
        bytes, 'stitch_${DateTime.now().millisecondsSinceEpoch}.jpg',
        saveGallery: saveGallery,
        message: saveGallery ? '已保存到相册' : '预览已更新');
  }
  final height = images.map((e) => e.height).reduce((a, b) => a > b ? a : b);
  final width = images.fold<int>(
      0, (sum, e) => sum + ((e.width * height) / e.height).round());
  final canvas = img.Image(width: width, height: height);
  img.fill(canvas, color: img.ColorRgba8(255, 255, 255, 255));
  var x = 0;
  for (final src in images) {
    final w = ((src.width * height) / src.height).round();
    final resized = img.copyResize(src, width: w, height: height);
    img.compositeImage(canvas, resized, dstX: x);
    x += w;
  }
  final bytes = Uint8List.fromList(img.encodeJpg(canvas, quality: 90));
  return _saveBytes(
      bytes, 'stitch_${DateTime.now().millisecondsSinceEpoch}.jpg',
      saveGallery: saveGallery,
      message: saveGallery ? '已保存到相册' : '预览已更新');
}
