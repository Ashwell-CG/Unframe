import 'package:file_selector/file_selector.dart';
import 'package:unframe_core/unframe_core.dart';

/// Photo import through the system file picker. file_selector supports
/// Android, iOS and web, so one implementation serves every target.
class FileSelectorImageImporter implements ImageImporter {
  const FileSelectorImageImporter();

  static const _images = XTypeGroup(
    label: 'Images',
    extensions: ['jpg', 'jpeg', 'png', 'webp', 'heic', 'heif'],
    mimeTypes: ['image/*'],
    uniformTypeIdentifiers: ['public.image'],
  );

  @override
  Future<List<ImportedImage>> pickImages({bool multiple = true}) async {
    final files = multiple
        ? await openFiles(acceptedTypeGroups: [_images])
        : [
            ?await openFile(acceptedTypeGroups: [_images]),
          ];
    return [
      for (final f in files)
        ImportedImage(
          name: f.name,
          bytes: await f.readAsBytes(),
          mimeType: f.mimeType,
        ),
    ];
  }
}
