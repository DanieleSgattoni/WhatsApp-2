import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';

class ImageUtils {
  /// Converte una stringa Base64 in XFile
  static Future<XFile?> base64ToXFile(
    String? base64String, {
    String filename = 'temp_image.jpg',
  }) async {
    try {
      if (base64String == null || base64String.isEmpty) {
        return null;
      }

      //Decodifica Base64 in bytes
      final Uint8List bytes = base64Decode(base64String);

      //Ottiene directory temporanea di sistema
      final tempDir = Directory.systemTemp;
      
      //Aggiunge timestamp univoco per evitare sovrapposizioni
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueFilename = '${filename.split('.')[0]}_$timestamp.jpg';
      
      //Crea file con path completo
      final tempFile = await File('${tempDir.path}/$uniqueFilename').create();
      
      //Scrive bytes nel file
      await tempFile.writeAsBytes(bytes);


      //Crea e ritorna XFile
      return XFile(tempFile.path);
    } 
    catch (e) {
      return null;
    }
  }

  /// Converte XFile in Base64
  static Future<String?> xFileToBase64(XFile xFile) async {
    try {
      final bytes = await xFile.readAsBytes();
      final base64String = base64Encode(bytes);
      return base64String;
    } 
    catch (e) {
      return null;
    }
  }
}