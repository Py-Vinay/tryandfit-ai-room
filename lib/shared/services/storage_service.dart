import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class StorageService {
  final _storage = FirebaseStorage.instance;
  final _auth = FirebaseAuth.instance;

  /// Uploads a photo from a local file path (mobile) or blob URL (web)
  /// to Firebase Storage under tryons/{uid}/{sessionId}/{filename}.jpg
  /// Returns the public download URL.
  Future<String> uploadPhoto({
    required String localPath,
    required String filename,
    required String sessionId,
  }) async {
    final uid = _auth.currentUser?.uid ?? 'guest';
    final ref = _storage.ref('tryons/$uid/$sessionId/$filename.jpg');
    final bytes = await XFile(localPath).readAsBytes();
    final snapshot = await ref.putData(
      bytes,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return snapshot.ref.getDownloadURL();
  }

  /// Uploads raw bytes (e.g. Gemini-generated image) to Storage.
  /// Returns the public download URL.
  Future<String> uploadGeneratedImage({
    required Uint8List bytes,
    required String sessionId,
  }) async {
    final uid = _auth.currentUser?.uid ?? 'guest';
    final ref = _storage.ref('tryons/$uid/$sessionId/result.png');
    final snapshot = await ref.putData(
      bytes,
      SettableMetadata(contentType: 'image/png'),
    );
    return snapshot.ref.getDownloadURL();
  }
}
