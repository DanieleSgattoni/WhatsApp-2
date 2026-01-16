import 'package:flutter/material.dart';
import 'dart:io';
import 'package:whatsapp_client/components/input_field.dart';
import 'package:image_picker/image_picker.dart';
import 'package:whatsapp_client/components/snackbar.dart';
import 'package:whatsapp_client/socket/socket_service.dart';

class GroupCreationScreen extends StatefulWidget {
  final List<Map<String, dynamic>> members;

  const GroupCreationScreen({super.key, required this.members});

  @override
  State<GroupCreationScreen> createState() => _GroupCreationScreenState();
}

class _GroupCreationScreenState extends State<GroupCreationScreen> {

  final TextEditingController _groupNameController = TextEditingController();
  XFile? _imageProfilePicture;
  bool _isUploading = false;

  Future<void> _takeProfilePicture() async {
    try {
      final XFile? image = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 50,
      );

      if (image != null) {
        setState(() {
          _imageProfilePicture = image; //Salva l'immagine locale
        });
      }
    }
    catch (e) {
      if (mounted) {
        CustomSnackBar.error(context, "Errore durante la selezione dell'immagine: $e");
      }
    }
  }

  Future<void> _uploadProfilePicture() async {
    try {
      final XFile? image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 50,
      );

      if (image != null) {
        setState(() {
          _imageProfilePicture = image; //Salva l'immagine locale
        });
      }

      
    }
    catch (e) {
      if (mounted) {
        CustomSnackBar.error(context, "Errore durante la selezione dell'immagine: $e");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        shadowColor: const Color.fromRGBO(245, 245, 245, 0.5),
        elevation: 4,
        backgroundColor:Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('Nuovo Gruppo', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      backgroundColor: Colors.white,
      floatingActionButton: FloatingActionButton(
        onPressed: () => SocketService().createGroup(
          name: _groupNameController.text,
          members: widget.members.map((user) => user['username'] as String).toList(),
          image: _imageProfilePicture,
        ),
        backgroundColor: const Color.fromARGB(255, 42, 165, 109),
        child: const Icon(Icons.check, color: Colors.white, size: 30),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [

            Stack(
              children: [
                CircleAvatar(
                  radius: 100,
                  backgroundColor: Colors.grey[300],
                  child: _imageProfilePicture != null
                    ? ClipOval(
                        child: Image.file(
                          File(_imageProfilePicture!.path),
                          width: 200,
                          height: 200,
                          fit: BoxFit.cover,
                        ),
                      )
                    : Icon(
                        Icons.people,
                        size: 100,
                        color: Colors.grey[700],
                      ),
                ),
                
                //Mostra caricamento durante upload
                if (_isUploading)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.5),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: CircularProgressIndicator(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),

                Positioned(
                  bottom: 5,
                  right: 5,
                  child: CircleAvatar(
                    radius: 25,
                    backgroundColor: const Color.fromARGB(255, 42, 165, 109),
                    child: IconButton(
                      icon: const Icon(
                        Icons.edit,
                        color: Colors.white,
                        size: 25,
                      ),
                      onPressed: _isUploading
                        ? null
                        : () {
                          showModalBottomSheet(
                            context: context,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(20),
                              ),
                            ),
                            builder: (context) => Container(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Foto profilo del gruppo',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  ListTile(
                                    leading: const Icon(
                                      Icons.camera_alt,
                                      color: Color.fromARGB(255, 42, 165, 109),
                                    ),
                                    title: const Text('Scatta foto'),
                                    onTap: () {
                                      Navigator.pop(context);
                                      _takeProfilePicture();
                                    },
                                  ),
                                  ListTile(
                                    leading: const Icon(
                                      Icons.photo_library,
                                      color: Color.fromARGB(255, 42, 165, 109),
                                    ),
                                    title: const Text('Scegli dalla galleria'),
                                    onTap: () {
                                      Navigator.pop(context);
                                      _uploadProfilePicture();
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      padding: const EdgeInsets.all(8),
                      constraints: const BoxConstraints(),
                    ),
                  ),
                ),
              ],
            ),

            SizedBox(height: 20),
        
            InputField(
              controller: _groupNameController,
              hintText: "Nome del gruppo",
              prefixIcon: Icons.group,
            ),

            SizedBox(height: 20),

            Text(
              "Partecipanti",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),

            SizedBox(height: 10),

            Center(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.start,
                children: widget.members.map((user) {
                  final username = user['username'];
                  final profilePicture = user['profile_picture'];
                  return SizedBox(
                    width: 80,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 25,
                              backgroundImage: profilePicture != null
                                ? FileImage(File(profilePicture.path))
                                : null,
                              child: profilePicture == null
                                ? Text(
                                    username[0].toUpperCase(),
                                  )
                                : null,
                            ),
                          ],
                        ),
                        SizedBox(height: 4),
                        Text(
                          user['fullname'] ?? user['username'],
                          style: TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            )
          ],
        ),
      ),
    );
  }
}