import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:learnly/extensions/context_extension.dart';
import 'dart:convert';
import 'dart:io';

class PostForumPage extends StatefulWidget {
  const PostForumPage({super.key});

  @override
  State<PostForumPage> createState() => _PostForumPageState();
}

class _PostForumPageState extends State<PostForumPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  bool _isLoading = false;
  String? _userRole;

  // Image handling
  final ImagePicker _picker = ImagePicker();
  List<File> _selectedImages = [];
  List<String> _imageBase64List = [];

  @override
  void initState() {
    super.initState();
    _determineUserRole();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _determineUserRole() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final educatorDoc = await _firestore
          .collection('educators')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();
      if (educatorDoc.docs.isNotEmpty) {
        setState(() => _userRole = 'Educator');
      } else {
        final studentDoc = await _firestore
            .collection('students')
            .where('uid', isEqualTo: user.uid)
            .limit(1)
            .get();
        if (studentDoc.docs.isNotEmpty) {
          setState(() => _userRole = 'Student');
        }
      }
    } catch (e) {
      print('Error determining user role: $e');
    }
  }

  Future<void> _pickImages() async {
    try {
      final List<XFile> images = await _picker.pickMultiImage();

      if (images.isNotEmpty) {
        setState(() => _isLoading = true);

        List<File> newFiles = [];
        List<String> newBase64 = [];

        for (XFile image in images) {
          if (_selectedImages.length + newFiles.length >= 5) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Maximum 5 images allowed')),
            );
            break;
          }

          final file = File(image.path);
          final bytes = await file.readAsBytes();

          // Check file size (max 5MB per image)
          if (bytes.length > 5 * 1024 * 1024) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Image ${image.name} is too large (max 5MB)')),
            );
            continue;
          }

          newFiles.add(file);
          newBase64.add(base64Encode(bytes));
        }

        setState(() {
          _selectedImages.addAll(newFiles);
          _imageBase64List.addAll(newBase64);
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking images: $e')),
      );
    }
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
      _imageBase64List.removeAt(index);
    });
  }

  Future<void> _postForum() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final user = _auth.currentUser;
      if (user == null || _userRole == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User not authenticated')),
        );
        return;
      }

      final forumData = {
        'userID': user.uid,
        _userRole == 'Educator' ? 'educatorId' : 'studentId': user.uid,
        'title': _titleController.text.trim(),
        'content': _contentController.text.trim(),
        'forumPostedDate': FieldValue.serverTimestamp(),
        'lastUpdateDate': FieldValue.serverTimestamp(),
        'userRole': _userRole,
        'viewCount': 0,
        'likeCount': 0,
        'commentCount': 0,
        'images': _imageBase64List, // Add images
        'hasImages': _imageBase64List.isNotEmpty,
      };

      // Add forum post to ForumPosts collection
      await _firestore.collection('ForumPosts').add(forumData);

      // Update forumPostsCount
      final collection = _userRole == 'Educator' ? 'educators' : 'students';
      final userDoc = await _firestore
          .collection(collection)
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();
      if (userDoc.docs.isNotEmpty) {
        await _firestore
            .collection(collection)
            .doc(userDoc.docs.first.id)
            .update({
          'forumPostsCount': FieldValue.increment(1),
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Forum post created successfully')),
      );
      Navigator.pop(context);
    } catch (e) {
      print('Error posting forum: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error posting forum: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          context.localizations.postForum,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    labelText: context.localizations.title ?? 'Title',
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a title';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _contentController,
                  decoration: InputDecoration(
                    labelText: context.localizations.content ?? 'Content',
                    border: const OutlineInputBorder(),
                  ),
                  maxLines: 5,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter content';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Image section
                Row(
                  children: [
                    Text(
                      context.localizations.image,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                    ),
                    const Spacer(),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white70,
                        foregroundColor: Colors.black,
                        side: const BorderSide(color: Colors.grey),
                      ),
                      onPressed: _selectedImages.length >= 5 ? null : _pickImages,
                      icon: const Icon(Icons.add_photo_alternate),
                      label: Text(
                          '${context.localizations.addImages} (${_selectedImages.length}/5)'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (_selectedImages.isNotEmpty)
                  Container(
                    height: 120,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _selectedImages.length,
                      itemBuilder: (context, index) {
                        return Container(
                          margin: const EdgeInsets.only(right: 8),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.file(
                                  _selectedImages[index],
                                  width: 120,
                                  height: 120,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () => _removeImage(index),
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      color: Colors.red,
                                      shape: BoxShape.circle,
                                    ),
                                    padding: const EdgeInsets.all(4),
                                    child: const Icon(
                                      Icons.close,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _postForum,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 48),
                  ),
                  child: Text(context.localizations.submit),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}