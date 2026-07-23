import 'package:cloudinary_public/cloudinary_public.dart';
import 'package:image_picker/image_picker.dart';

/// Cross-platform Cloudinary upload helper.
///
/// Accepts a [XFile] (returned by `image_picker`) which works on web, Android,
/// iOS, desktop. The file's bytes are read via [XFile.readAsBytes] and uploaded
/// using [CloudinaryFile.fromBytesData], which avoids any reliance on
/// filesystem paths that don't exist on web.
class CloudinaryHelper {
  static Future<String> uploadFileToCloudinary(XFile file) async {
    final cloudinary =
        CloudinaryPublic('dbhsvbsjj', 'ml_default', cache: false);

    final bytes = await file.readAsBytes();

    final response = await cloudinary.uploadFile(
      CloudinaryFile.fromBytesData(
        bytes,
        identifier: file.name,
        resourceType: CloudinaryResourceType.Image,
      ),
    );

    return response.secureUrl;
  }
}
