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
    final bytes = await XFile(localPath).readAsBytes();
    return uploadBytes(bytes: bytes, filename: filename, sessionId: sessionId);
  }

  /// Uploads already-in-memory photo bytes (e.g. a decoded default photo
  /// or saved outfit photo) — same destination shape as [uploadPhoto],
  /// for callers that already have bytes and don't need a file re-read.
  Future<String> uploadBytes({
    required Uint8List bytes,
    required String filename,
    required String sessionId,
  }) async {
    final uid = _auth.currentUser?.uid ?? 'guest';
    final ref = _storage.ref('tryons/$uid/$sessionId/$filename.jpg');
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
