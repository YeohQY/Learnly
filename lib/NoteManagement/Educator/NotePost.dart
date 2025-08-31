import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

class NotePostPage extends StatefulWidget {
  const NotePostPage({super.key});

  @override
  State<NotePostPage> createState() => _NotePost();
}

class _NotePost extends State<NotePostPage> {
  Map<String, dynamic>? _userData;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ImagePicker _picker = ImagePicker();

  final _titleController = TextEditingController();
  final _chapterController = TextEditingController();
  String? _selectedSubject;
  final _descriptionController = TextEditingController();
  String? _selectedType;
  bool _isUploading = false;
  bool _hasUploadedFiles() {
    return _uploadedFiles.isNotEmpty;
  }

  // Multiple files storage
  List<Map<String, dynamic>> _uploadedFiles = [];

  // Subject options
  final List<String> _subjectOptions = [
    'Bahasa Melayu',
    'English',
    'Mathematics',
    'History',
    'Science',
  ];

  static const String _streamableUsername = 'yeohqiyaoahyao@gmail.com';
  static const String _streamablePassword = 'Yeohqiyaoahyao@5546';

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  Future<void> _fetchUserData() async {
    final user = _auth.currentUser;
    if (user != null) {
      try {
        final snapshot = await _firestore
            .collection('educators')
            .where('uid', isEqualTo: user.uid)
            .limit(1)
            .get();
        if (snapshot.docs.isNotEmpty) {
          setState(() {
            _userData = snapshot.docs.first.data();
          });
        }
      } catch (e) {
        print('Error fetching user data: $e');
      }
    }
  }

  // Helper method to create Streamable auth header
  String _getStreamableAuthHeader(String username, String password) {
    final credentials = base64Encode(utf8.encode('$username:$password'));
    return 'Basic $credentials';
  }



  Future<void> _pickImages() async {
    if (_isUploading) return;

    setState(() => _isUploading = true);

    try {
      final pickedFiles = await _picker.pickMultiImage(
        imageQuality: 70,
        maxWidth: 800,
        maxHeight: 800,
      );

      if (pickedFiles.isNotEmpty) {
        for (var pickedFile in pickedFiles) {
          try {
            late Uint8List bytes;
            if (kIsWeb) {
              bytes = await pickedFile.readAsBytes();
            } else {
              final file = File(pickedFile.path);
              if (await file.exists()) {
                bytes = await file.readAsBytes();
              } else {
                continue;
              }
            }

            if (bytes.length > 2 * 1024 * 1024) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Image ${pickedFile.name} is too large (max 2MB)')),
                );
              }
              continue;
            }

            final base64String = base64Encode(bytes);
            final fileData = {
              'type': 'image',
              'name': pickedFile.name,
              'base64': base64String,
              'size': bytes.length,
            };

            setState(() {
              _uploadedFiles.add(fileData);
            });
          } catch (e) {
            print('Error processing image ${pickedFile.name}: $e');
          }
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${pickedFiles.length} images uploaded successfully!'), backgroundColor: Colors.green,),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking images: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  Future<void> _pickPdf() async {
    if (_isUploading) return;
    setState(() => _isUploading = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
      );
      if (result != null) {
        final platformFile = result.files.single;
        Uint8List? bytes;
        if (platformFile.bytes != null) {
          bytes = platformFile.bytes!;
        } else if (platformFile.path != null) {
          final file = File(platformFile.path!);
          bytes = await file.readAsBytes();
        }
        if (bytes == null) {
          throw Exception('Failed to read file bytes');
        }
        if (bytes.length > 600 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('PDF is too large. Try compressing or selecting a smaller file.'),
                  backgroundColor: Colors.red,
                ),
            );
          }
          return;
        }
        final base64String = base64Encode(bytes);
        final fileData = {
          'type': 'pdf',
          'name': platformFile.name,
          'base64': base64String,
          'size': bytes.length,
        };
        setState(() {
          _uploadedFiles.add(fileData);
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('PDF uploaded successfully!'), backgroundColor: Colors.green,),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking PDF: ${e.toString()}')),
        );
      }
    } finally {
      setState(() => _isUploading = false);
    }
  }

  Future<void> _pickVideo() async {
    if (_isUploading) return;
    setState(() => _isUploading = true);

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.video,
        allowMultiple: false,
      );

      if (result != null) {
        final platformFile = result.files.single;

        // Show uploading message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Uploading video...'),
              duration: Duration(seconds: 5),
            ),
          );
        }

        print('🎬 Starting video upload: ${platformFile.name}');

        // Use your friend's method with authentication
        final streamableUrl = await _uploadVideoToStreamableWithAuth(platformFile);

        if (streamableUrl != null && streamableUrl.isNotEmpty) {
          print('✅ Upload successful: $streamableUrl');

          final fileData = {
            'type': 'video',
            'name': platformFile.name,
            'url': streamableUrl,
            'size': platformFile.size,
          };

          setState(() {
            _uploadedFiles.add(fileData);
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Video uploaded successfully!'),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        } else {
          throw Exception('Failed to get valid Streamable URL');
        }
      }
    } catch (e) {
      print('❌ Video upload error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error uploading video: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      setState(() => _isUploading = false);
    }
  }

  Future<String?> _uploadVideoToStreamableWithAuth(PlatformFile platformFile) async {
    const maxRetries = 3;

    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        print('📤 Upload attempt $attempt/$maxRetries for: ${platformFile.name}');

        final uri = Uri.parse('https://api.streamable.com/upload');
        final request = http.MultipartRequest('POST', uri);

        // Add authentication header
        request.headers['Authorization'] = _getStreamableAuthHeader(
            _streamableUsername,
            _streamablePassword
        );

        // Add the video file
        if (kIsWeb) {
          // For web, use bytes
          if (platformFile.bytes != null) {
            request.files.add(
              http.MultipartFile.fromBytes(
                'file',
                platformFile.bytes!,
                filename: platformFile.name,
              ),
            );
          } else {
            throw Exception('Cannot read file bytes on web');
          }
        } else {
          // For mobile/desktop, use file path
          if (platformFile.path != null) {
            request.files.add(
              await http.MultipartFile.fromPath('file', platformFile.path!),
            );
          } else {
            throw Exception('File path is null');
          }
        }

        print('🚀 Sending authenticated request to Streamable (attempt $attempt)...');

        // Send request with timeout
        final response = await request.send().timeout(
          const Duration(minutes: 15), // Longer timeout for authenticated uploads
          onTimeout: () {
            throw Exception('Upload timeout - please try with a smaller video');
          },
        );

        print('📡 Response status: ${response.statusCode}');

        if (response.statusCode == 200) {
          final responseBody = await response.stream.bytesToString();
          print('📋 Response body: $responseBody');

          try {
            final jsonResponse = json.decode(responseBody);
            final shortcode = jsonResponse['shortcode'];

            if (shortcode != null && shortcode.toString().isNotEmpty) {
              final streamableUrl = 'https://streamable.com/$shortcode';
              print('✅ Upload successful! URL: $streamableUrl');
              return streamableUrl;
            } else {
              print('❌ No shortcode in response: $jsonResponse');
            }
          } catch (e) {
            print('❌ Error parsing JSON response: $e');
            print('Raw response: $responseBody');
          }
        } else if (response.statusCode == 401) {
          print('❌ Authentication failed - check credentials');
          final errorBody = await response.stream.bytesToString();
          print('Error response: $errorBody');
          return null; // Don't retry on auth failure
        } else if (response.statusCode == 429) {
          // Rate limited - wait before retry
          print('⏳ Rate limited, waiting before retry...');
          await Future.delayed(Duration(seconds: attempt * 3));
          continue;
        } else {
          final errorBody = await response.stream.bytesToString();
          print('❌ Upload failed with status ${response.statusCode}');
          print('Error response: $errorBody');
        }

        // Wait before retry (except on last attempt)
        if (attempt < maxRetries) {
          await Future.delayed(Duration(seconds: attempt * 2));
        }

      } catch (e) {
        print('❌ Upload attempt $attempt failed: $e');
        if (attempt == maxRetries) {
          return null;
        }
        // Wait before retry
        await Future.delayed(Duration(seconds: attempt * 2));
      }
    }

    return null;
  }

  void _showPdfPreview(Map<String, dynamic> fileData) async {
    try {
      final bytes = base64Decode(fileData['base64']);
      showDialog(
        context: context,
        builder: (context) => Dialog(
          insetPadding: const EdgeInsets.all(20),
          child: Container(
            width: double.maxFinite,
            height: double.maxFinite,
            child: Column(
              children: [
                AppBar(
                  title: Text(
                    fileData['name'],
                    style: const TextStyle(fontSize: 18),
                  ),
                  automaticallyImplyLeading: false,
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Expanded(
                  child: Container(
                    child: _buildMobilePdfViewer(bytes, fileData['name']),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      print('Error showing PDF preview: $e');
      _showError('Failed to load PDF preview');
    }
  }

  Widget _buildMobilePdfViewer(Uint8List bytes, String fileName) {
    return FutureBuilder<String>(
      future: _savePdfToTempFile(bytes, fileName),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text('Error loading PDF: ${snapshot.error}'),
              ],
            ),
          );
        }

        return PDFView(
          filePath: snapshot.data!,
          enableSwipe: true,
          swipeHorizontal: false,
          autoSpacing: false,
          pageFling: false,
          pageSnap: true,
          defaultPage: 0,
          fitPolicy: FitPolicy.BOTH,
          preventLinkNavigation: false,
          onRender: (pages) {
            print('PDF rendered with $pages pages');
          },
          onError: (error) {
            print('PDF error: $error');
          },
          onPageError: (page, error) {
            print('PDF page $page error: $error');
          },
        );
      },
    );
  }

  Future<String> _savePdfToTempFile(Uint8List bytes, String fileName) async {
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/$fileName');
    await file.writeAsBytes(bytes);
    return file.path;
  }

  Future<void> _publishMaterial() async {
    // Validation
    if (_titleController.text.trim().isEmpty) {
      _showError('Please enter a title');
      return;
    }
    if (_selectedSubject == null) {
      _showError('Please select a subject');
      return;
    }
    if (_chapterController.text.trim().isEmpty) {
      _showError('Please enter a chapter name');
      return;
    }
    if (_descriptionController.text.trim().isEmpty) {
      _showError('Please enter a description');
      return;
    }

    if (!_hasUploadedFiles()) {
      _showError('Please upload at least one file (image, PDF, or video)');
      return;
    }

    String materialType;
    final fileTypes = _uploadedFiles.map((file) => file['type']).toSet();
    if (fileTypes.length == 1) {
      // Single type
      materialType = fileTypes.first.toString().toUpperCase();
      if (materialType == 'IMAGE') materialType = 'Image';
      if (materialType == 'PDF') materialType = 'PDF';
      if (materialType == 'VIDEO') materialType = 'Video';
    } else {
      // Mixed types
      materialType = 'Mixed';
    }

    // For video type, ensure all videos have valid URLs
    if (_selectedType == 'Video') {
      final invalidVideos = _uploadedFiles.where((file) =>
      file['type'] == 'video' && (file['url'] == null || file['url'].toString().isEmpty)
      ).toList();

      if (invalidVideos.isNotEmpty) {
        _showError('Some videos failed to upload. Please try uploading them again.');
        return;
      }
    }

    setState(() => _isUploading = true);

    try {
      final user = _auth.currentUser;
      if (user == null) {
        _showError('User not authenticated');
        return;
      }

      _showSuccess('Publishing material...');

      final materialId = DateTime.now().millisecondsSinceEpoch.toString();
      final chapterName = _chapterController.text.trim();

      // Prepare files data with proper structure
      final List<Map<String, dynamic>> filesData = _uploadedFiles.map((file) {
        final Map<String, dynamic> fileData = {
          'name': file['name'],
          'type': file['type'],
          'size': file['size'],
        };

        if (file['type'] == 'video') {
          fileData['url'] = file['url']; // Store Streamable URL
        } else {
          fileData['base64'] = file['base64']; // Store base64 for images/PDFs
        }

        return fileData;
      }).toList();

      print('💾 Files data to save: $filesData');

      final materialData = {
        'educatorId': user.uid,
        'materialId': materialId,
        'materialTitle': _titleController.text.trim(),
        'materialDescription': _descriptionController.text.trim(),
        'materialSubject': _selectedSubject,
        'materialChapter': chapterName,
        'postedDate': FieldValue.serverTimestamp(),
        'lastUpdateDate': FieldValue.serverTimestamp(),
        'totalViews': 0,
        'files': filesData,
        'educatorName': _userData?['name'] ?? 'Unknown Educator',
      };

      // Update chapters list
      final subjectRef = _firestore.collection('LearningMaterials').doc(_selectedSubject!);
      final subjectSnap = await subjectRef.get();
      List<String> chapters = subjectSnap.exists ? List<String>.from(subjectSnap.data()!['chapters'] ?? []) : [];
      if (!chapters.contains(chapterName)) {
        chapters.add(chapterName);
        await subjectRef.set({'chapters': chapters}, SetOptions(merge: true));
      }

      // Save to Firestore
      await _firestore
          .collection('LearningMaterials')
          .doc(_selectedSubject!)
          .collection(chapterName)
          .doc(materialId)
          .set(materialData);

      print('✅ Material saved to Firestore successfully');

      try {
        final educatorQuery = await _firestore
            .collection('educators')
            .where('uid', isEqualTo: user.uid)
            .limit(1)
            .get();

        if (educatorQuery.docs.isNotEmpty) {
          await educatorQuery.docs.first.reference.update({
            'materialsPostedCount': FieldValue.increment(1),
          });
        }
      } catch (e) {
        print('Error updating educator count: $e');
      }

      _showSuccess('Material published successfully!');
      _clearForm();
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      print('❌ Publish error: $e');
      _showError('Failed to publish material: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  void _removeFile(int index) {
    setState(() {
      _uploadedFiles.removeAt(index);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('File removed')),
    );
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _showSuccess(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _clearForm() {
    _titleController.clear();
    _chapterController.clear();
    _descriptionController.clear();
    setState(() {
      _selectedSubject = null;
      _selectedSubject = null;
      _uploadedFiles.clear();
    });
  }

  void _showVideoPreview(Map<String, dynamic> fileData) {
    if (fileData['url'] == null) return;

    try {
      final shortcode = Uri.parse(fileData['url']).pathSegments.last;
      final thumbnailUrl = 'https://cdn-cf-east.streamable.com/image/$shortcode.jpg';

      showDialog(
        context: context,
        builder: (context) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppBar(
                title: Text(fileData['name'],style: const TextStyle(fontSize: 18),),
                automaticallyImplyLeading: false,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        thumbnailUrl,
                        width: 300,
                        height: 280,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            width: 250,
                            height: 180,
                            child: const Center(child: CircularProgressIndicator()),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            width: 250,
                            height: 180,
                            color: Colors.grey[300],
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.video_file, size: 48, color: Colors.grey),
                                SizedBox(height: 8),
                                Text('Video thumbnail not available'),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      print('❌ Error showing video preview: $e');
    }
  }

  // TEST method to verify video thumbnail
  void _testVideoThumbnail(String streamableUrl) {
    try {
      final shortcode = Uri.parse(streamableUrl).pathSegments.last;
      final thumbnailUrl = 'https://cdn-cf-east.streamable.com/image/$shortcode.jpg';

      print('🖼️ Testing thumbnail URL: $thumbnailUrl');

      showDialog(
        context: context,
        builder: (context) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppBar(
                title: const Text('Video Thumbnail Test'),
                automaticallyImplyLeading: false,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text('Streamable URL: $streamableUrl'),
                    const SizedBox(height: 8),
                    Text('Thumbnail URL: $thumbnailUrl'),
                    const SizedBox(height: 16),
                    Image.network(
                      thumbnailUrl,
                      width: 200,
                      height: 150,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return const CircularProgressIndicator();
                      },
                      errorBuilder: (context, error, stackTrace) {
                        print('❌ Thumbnail error: $error');
                        return Container(
                          width: 200,
                          height: 150,
                          color: Colors.grey[300],
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.error, color: Colors.red),
                              Text('Thumbnail failed to load'),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      print('❌ Error testing thumbnail: $e');
    }
  }

  Widget _buildFilePreview(Map<String, dynamic> fileData, int index) {
    final type = fileData['type'];
    final name = fileData['name'];
    final size = fileData['size'];

    return Card(
      color: Colors.white70,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: Icon(
          type == 'image' ? Icons.image :
          type == 'pdf' ? Icons.picture_as_pdf :
          Icons.video_file,
          color: type == 'image' ? Colors.green :
          type == 'pdf' ? Colors.red :
          Colors.blue,
          size: 32,
        ),
        title: Text(
          name,
          style: const TextStyle(fontWeight: FontWeight.bold),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Size: ${(size / 1024).toStringAsFixed(1)} KB'),
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete, color: Colors.red),
          onPressed: _isUploading ? null : () => _removeFile(index),
        ),
        onTap: _isUploading ? null : () {
          if (type == 'image') {
            _showImagePreview(fileData);
          } else if (type == 'pdf') {
            _showPdfPreview(fileData);
          } else if (type == 'video') {
            _showVideoPreview(fileData);
          }
        },
      ),
    );
  }

  void _showImagePreview(Map<String, dynamic> fileData) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              backgroundColor: Colors.white,
              title: Text(fileData['name'],style: const TextStyle(fontSize: 18),),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            Flexible(
              child: Image.memory(
                base64Decode(fileData['base64']),
                fit: BoxFit.contain,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Post Learning Materials',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: [
                    Icon(
                      Icons.library_books,
                      color: Colors.indigo[600],
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Material Details',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                TextFormField(
                  controller: _titleController,
                  enabled: !_isUploading,
                  decoration: InputDecoration(
                    labelText: 'Material Title',
                    prefixIcon: const Icon(Icons.menu_book_outlined, color: Colors.indigo),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                const SizedBox(height: 16),

                DropdownButtonFormField<String>(
                  value: _selectedSubject,
                  onChanged: _isUploading ? null : (value) {
                    setState(() {
                      _selectedSubject = value;
                    });
                  },
                  items: _subjectOptions.map((subject) {
                    return DropdownMenuItem<String>(
                      value: subject,
                      child: Text(subject),
                    );
                  }).toList(),
                  decoration: InputDecoration(
                    labelText: 'Subject',
                    prefixIcon: const Icon(Icons.book, color: Colors.indigo),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                const SizedBox(height: 16),

                TextField(
                  controller: _chapterController,
                  enabled: !_isUploading,
                  decoration: InputDecoration(
                    labelText: 'Chapter',
                    prefixIcon: const Icon(Icons.folder, color: Colors.indigo),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _isUploading ? null : _pickImages,
                        icon: const Icon(Icons.add_photo_alternate, color: Colors.white,),
                        label: const Text('Add Images'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.all(12),
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _isUploading ? null : _pickPdf,
                        icon: const Icon(Icons.picture_as_pdf, color: Colors.white,),
                        label: const Text('Add PDF'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.all(12),
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: _isUploading ? null : _pickVideo,
                  icon: const Icon(Icons.video_file_rounded, color: Colors.white,),
                  label: const Text('Add Video'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.all(12),
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                ),

                const SizedBox(height: 16),

                // File upload buttons
                if (_selectedType == 'Image')
                  ElevatedButton.icon(
                    onPressed: _isUploading ? null : _pickImages,
                    icon: const Icon(Icons.add_photo_alternate),
                    label: const Text('Add Images'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                    ),
                  ),

                if (_selectedType == 'PDF')
                  ElevatedButton.icon(
                    onPressed: _isUploading ? null : _pickPdf,
                    icon: const Icon(Icons.picture_as_pdf),
                    label: const Text('Add PDF'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                    ),
                  ),

                if (_selectedType == 'Video')
                  ElevatedButton.icon(
                    onPressed: _isUploading ? null : _pickVideo,
                    icon: const Icon(Icons.video_file),
                    label: const Text('Add Video (Authenticated)'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),

                const SizedBox(height: 16),

                // Display uploaded files
                if (_uploadedFiles.isNotEmpty) ...[
                  const Text(
                    'Uploaded Files:',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _uploadedFiles.length,
                    itemBuilder: (context, index) => _buildFilePreview(_uploadedFiles[index], index),
                  ),
                  const SizedBox(height: 16),
                ],

                TextField(
                  controller: _descriptionController,
                  enabled: !_isUploading,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                    hintText: 'Enter Description...',
                    alignLabelWithHint: true,
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 24),

                ElevatedButton(
                  onPressed: _isUploading ? null : _publishMaterial,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey,
                  ),
                  child: _isUploading
                      ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                      SizedBox(width: 8),
                      Text('Publishing...'),
                    ],
                  )
                      : const Text(
                    'Publish Material',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _chapterController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }
}