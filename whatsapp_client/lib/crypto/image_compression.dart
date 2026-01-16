import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';


Future<Uint8List?> compressImage(XFile image) async {
  try {
    final bytes = await image.readAsBytes();
    
    //Comprime l'immagine (qualità 25%)
    final compressedBytes = await FlutterImageCompress.compressWithList(
      bytes,
      minWidth: 400,
      minHeight: 400,
      quality: 25,
      format: CompressFormat.jpeg,
    );
    return compressedBytes;
  } 
  catch (e) {
    return null;
  }
}