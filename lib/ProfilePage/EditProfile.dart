import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:learnly/extensions/context_extension.dart';
import 'package:learnly/l10n/l10n.dart';

import 'package:flutter/services.dart';
import 'dart:typed_data';

class EditProfilePage extends StatefulWidget {
  final Map<String, dynamic> userData;
  final VoidCallback onUpdate;

  const EditProfilePage({
    super.key,
    required this.userData,
    required this.onUpdate,
  });

  @override
  _EditProfilePageState createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _institutionController;
  late TextEditingController _qualificationController;
  String? _profileImageBase64;
  String? _qualificationImageBase64;
  final ImagePicker _picker = ImagePicker();
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.userData['userName'] ?? '');
    _emailController = TextEditingController(text: widget.userData['userEmail'] ?? '');
    _institutionController = TextEditingController(text: widget.userData['institution'] ?? '');
    _qualificationController = TextEditingController(text: widget.userData['qualification'] ?? '');
    _profileImageBase64 = widget.userData['userPicture'];
    _qualificationImageBase64 = widget.userData['qualificationDocument'];
  }

  Future<void> _pickImage(bool isProfileImage) async {
    setState(() => _isUploading = true);

    try {
      final pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1024,
        maxHeight: 1024,
      );

      if (pickedFile != null) {
        final bytes = await pickedFile.readAsBytes();
        final base64String = base64Encode(bytes);

        setState(() {
          if (isProfileImage) {
            _profileImageBase64 = base64String;
          } else {
            _qualificationImageBase64 = base64String;
          }
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(isProfileImage
                ? context.localizations.profileImageUploaded
                : context.localizations.qualificationImageUploaded)),
          );
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image selection canceled')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
        debugPrint('Image picker error: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  Future<void> _saveChanges() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isUploading = true;
      });

      try {
        final user = FirebaseAuth.instance.currentUser!;
        final uid = user.uid;

        // Determine collection (students or educators)
        QuerySnapshot snapshot = await FirebaseFirestore.instance
            .collection('students')
            .where('uid', isEqualTo: uid)
            .limit(1)
            .get();

        if (snapshot.docs.isEmpty) {
          snapshot = await FirebaseFirestore.instance
              .collection('educators')
              .where('uid', isEqualTo: uid)
              .limit(1)
              .get();
        }

        if (snapshot.docs.isNotEmpty) {
          final docRef = snapshot.docs.first.reference;
          final updateData = {
            'userName': _nameController.text.trim(),
            'userEmail': _emailController.text.trim(),
            if (_profileImageBase64 != null && _profileImageBase64!.isNotEmpty)
              'userPicture': _profileImageBase64,
            if (widget.userData['userRole'] == 'Educator') ...{
              'institution': _institutionController.text.trim(),
              'qualification': _qualificationController.text.trim(),
              if (_qualificationImageBase64 != null && _qualificationImageBase64!.isNotEmpty)
                'qualificationDocument': _qualificationImageBase64,
            },
          };

          await docRef.update(updateData);

          widget.onUpdate();
          if (mounted) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.localizations.changesSaved)),
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Error: User document not found')),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error saving changes: ${e.toString()}')),
          );
        }
        print('Firestore update error: $e');
      } finally {
        if (mounted) {
          setState(() {
            _isUploading = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEducator = widget.userData['userRole'] == 'Educator';

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
        title: Text(
          context.localizations.editProfile,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Center(
                      child: GestureDetector(
                        onTap: _isUploading ? null : () => _pickImage(true),
                        child: CircleAvatar(
                          radius: 50,
                          backgroundImage: _profileImageBase64 != null && _profileImageBase64!.isNotEmpty
                              ? MemoryImage(base64Decode(_profileImageBase64!))
                              : const AssetImage('assets/images/defaultUser.png') as ImageProvider,
                          child: _profileImageBase64 == null || _profileImageBase64!.isEmpty
                              ? const Icon(Icons.person, size: 50)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(labelText: context.localizations.name),
                      validator: (value) =>
                      value!.isEmpty ? context.localizations.fieldRequired : null,
                    ),
                    TextFormField(
                      controller: _emailController,
                      decoration: InputDecoration(labelText: context.localizations.email),
                      enabled: false,
                    ),
                    if (isEducator) ...[
                      TextFormField(
                        controller: _institutionController,
                        decoration: InputDecoration(labelText: context.localizations.institution),
                        validator: (value) =>
                        value!.isEmpty ? context.localizations.fieldRequired : null,
                      ),
                      TextFormField(
                        controller: _qualificationController,
                        decoration: InputDecoration(labelText: context.localizations.qualification),
                        validator: (value) =>
                        value!.isEmpty ? context.localizations.fieldRequired : null,
                      ),
                      const SizedBox(height: 10),

                      Center(
                        child: ElevatedButton(
                          onPressed: _isUploading ? null : () => _pickImage(false),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueAccent, // button color
                            foregroundColor: Colors.white,      // text color
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8), // rounded corners
                            ),
                          ),
                          child: Text(context.localizations.changeQualificationImage),
                        ),
                      ),

                      if (_qualificationImageBase64 != null && _qualificationImageBase64!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Center(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12), // border radius
                              child: Image.memory(
                                base64Decode(_qualificationImageBase64!),
                                height: 150,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) => const Icon(Icons.error),
                              ),
                            ),
                          ),
                        ),

                    ],
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _isUploading ? null : _saveChanges,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.grey[50],
                        minimumSize: const Size(double.infinity, 50),
                      ),
                      child: Text(context.localizations.save),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_isUploading)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _institutionController.dispose();
    _qualificationController.dispose();
    super.dispose();
  }
}