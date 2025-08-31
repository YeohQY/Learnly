import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'NoteDetailEdit.dart';

class NoteEditPage extends StatefulWidget {
  const NoteEditPage({super.key});

  @override
  State<NoteEditPage> createState() => _NoteEditPageState();
}

class _NoteEditPageState extends State<NoteEditPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Map<String, dynamic>? _userData;
  List<Map<String, dynamic>> _myMaterials = [];
  bool _isLoading = true;
  String? _selectedSubject;
  String? _selectedChapter;
  List<String> _chapters = []; // Add this line

  final List<String> _subjectOptions = [
    'All Subjects',
    'Bahasa Melayu',
    'English',
    'Mathematics',
    'History',
    'Science',
  ];

  final Map<String, Color> _subjectColors = {
    'Bahasa Melayu': Colors.purple,
    'English': Colors.blue,
    'Mathematics': Colors.orange,
    'History': Colors.green,
    'Science': Colors.red,
  };

  @override
  void initState() {
    super.initState();
    _selectedSubject = 'All Subjects';
    _fetchUserData();
    _fetchMyMaterials();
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

  Future<List<String>> _getUserChaptersFromSubject(String subject, String userId) async {
    Set<String> userChapters = {};

    try {
      final subjectRef = _firestore.collection('LearningMaterials').doc(subject);
      final subjectSnap = await subjectRef.get();

      if (subjectSnap.exists) {
        List<String> allChapters = List<String>.from(subjectSnap.data()!['chapters'] ?? []);

        // Check each chapter to see if it has materials from this user
        for (String chapter in allChapters) {
          final querySnapshot = await subjectRef
              .collection(chapter)
              .where('educatorId', isEqualTo: userId)
              .limit(1) // We only need to know if at least one exists
              .get();

          if (querySnapshot.docs.isNotEmpty) {
            userChapters.add(chapter);
          }
        }
      }
    } catch (e) {
      print('Error fetching user chapters from $subject: $e');
    }

    return userChapters.toList();
  }

  Future<void> _fetchChapters() async {
    if (_selectedSubject == null || _selectedSubject == 'All Subjects') {
      setState(() {
        _chapters = [];
        _selectedChapter = null;
      });
      return;
    }

    final user = _auth.currentUser;
    if (user == null) {
      setState(() {
        _chapters = [];
        _selectedChapter = null;
      });
      return;
    }

    try {
      // Get only chapters that have materials from this user
      final List<String> userChapters = await _getUserChaptersFromSubject(_selectedSubject!, user.uid);

      setState(() {
        if (userChapters.isNotEmpty) {
          _chapters = ['All Chapters', ...userChapters];
          _selectedChapter = 'All Chapters';
        } else {
          _chapters = [];
          _selectedChapter = null;
        }
      });
    } catch (e) {
      print('Error fetching chapters: $e');
      setState(() {
        _chapters = [];
        _selectedChapter = null;
      });
    }
  }

  Future<void> _fetchMyMaterials() async {
    setState(() => _isLoading = true);

    final user = _auth.currentUser;
    if (user == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      List<Map<String, dynamic>> allMaterials = [];

      // Fetch materials based on selected subject
      if (_selectedSubject == 'All Subjects') {
        // Fetch from all subjects
        for (String subject in _subjectOptions.where((s) => s != 'All Subjects')) {
          final materials = await _fetchSubjectMaterials(subject, user.uid);
          allMaterials.addAll(materials);
        }
      } else {
        // Fetch from selected subject only
        final materials = await _fetchSubjectMaterials(_selectedSubject!, user.uid);
        allMaterials.addAll(materials);
      }

      // Sort by date (newest first)
      allMaterials.sort((a, b) {
        final aDate = a['postedDate'] as Timestamp?;
        final bDate = b['postedDate'] as Timestamp?;
        if (aDate == null || bDate == null) return 0;
        return bDate.compareTo(aDate);
      });

      setState(() {
        _myMaterials = allMaterials;
        _isLoading = false;
      });
    } catch (e) {
      print('Error fetching materials: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<List<Map<String, dynamic>>> _fetchSubjectMaterials(String subject, String userId) async {
    List<Map<String, dynamic>> materials = [];

    try {
      final subjectRef = _firestore.collection('LearningMaterials').doc(subject);
      final subjectSnap = await subjectRef.get();

      if (subjectSnap.exists) {
        List<String> chapters = List<String>.from(subjectSnap.data()!['chapters'] ?? []);

        // Filter by selected chapter if applicable
        if (_selectedChapter != null && _selectedChapter != 'All Chapters') {
          chapters = chapters.where((c) => c == _selectedChapter).toList();
        }

        for (String chapter in chapters) {
          final querySnapshot = await subjectRef
              .collection(chapter)
              .where('educatorId', isEqualTo: userId)
              .get();

          for (var doc in querySnapshot.docs) {
            final data = doc.data();
            data['documentId'] = doc.id;
            data['subject'] = subject;
            data['chapter'] = chapter;
            materials.add(data);
          }
        }
      }
    } catch (e) {
      print('Error fetching materials from $subject: $e');
    }

    return materials;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Edit My Materials',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Filter Section
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  spreadRadius: 1,
                  blurRadius: 3,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  value: _selectedSubject,
                  onChanged: (value) {
                    setState(() {
                      _selectedSubject = value;
                      _selectedChapter = null;
                    });
                    _fetchChapters(); // Add this line
                    _fetchMyMaterials();
                  },
                  items: _subjectOptions.map((subject) {
                    return DropdownMenuItem<String>(
                      value: subject,
                      child: Text(subject),
                    );
                  }).toList(),
                  decoration: InputDecoration(
                    labelText: 'Filter by Subject',
                    prefixIcon: const Icon(Icons.book, color: Colors.indigo),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                // Add Chapter Filter
                if (_chapters.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _selectedChapter,
                    onChanged: (value) {
                      setState(() {
                        _selectedChapter = value;
                      });
                      _fetchMyMaterials();
                    },
                    items: _chapters.map((chapter) {
                      return DropdownMenuItem<String>(
                        value: chapter,
                        child: Text(chapter),
                      );
                    }).toList(),
                    decoration: InputDecoration(
                      labelText: 'Filter by Chapter',
                      prefixIcon: const Icon(
                        Icons.folder,
                        color: Colors.indigo,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Materials List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _myMaterials.isEmpty
                ? _buildEmptyState()
                : RefreshIndicator(
              onRefresh: _fetchMyMaterials,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _myMaterials.length,
                itemBuilder: (context, index) {
                  return _buildMaterialCard(_myMaterials[index]);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.library_books_outlined,
            size: 100,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No materials posted yet',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your posted materials will appear here',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMaterialCard(Map<String, dynamic> material) {
    final files = material['files'] as List<dynamic>? ?? [];
    final fileCount = files.length;

    // Determine material type based on files
    String materialType = 'Mixed';
    if (files.isNotEmpty) {
      final fileTypes = files.map((f) => f['type']).toSet();
      if (fileTypes.length == 1) {
        materialType = fileTypes.first.toString().toUpperCase();
        if (materialType == 'IMAGE') materialType = 'Image';
        if (materialType == 'PDF') materialType = 'PDF';
        if (materialType == 'VIDEO') materialType = 'Video';
      }
    }

    return Card(
      color: Colors.white,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => NoteDetailEditPage(
                materialData: {
                  ...material,
                  'materialType': materialType,
                },
              ),
            ),
          );

          if (result == true || result == 'deleted') {
            _fetchMyMaterials();
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      material['materialTitle'] ?? 'Untitled',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _subjectColors[material['materialSubject']],
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      material['materialSubject'] ?? 'Unknown',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Chapter : ${material['materialChapter'] ?? ''}',
                style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),

              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.visibility, size: 16, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        '${material['totalViews'] ?? 0} views',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                  SizedBox(width: 14),
                  Row(
                    children: [
                      Icon(
                        Icons.attach_file,
                        size: 16,
                        color: Colors.grey[600],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$fileCount file${fileCount != 1 ? 's' : ''}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ],
              ),

              SizedBox(height: 14),

              Row(
                children: [
                  Icon(Icons.calendar_today, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    'Created at: ${_formatDate(material['postedDate'].toDate())} — ${_formatTime(material['postedDate'].toDate())}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),

              SizedBox(height: 10),

              Row(
                children: [
                  Icon(Icons.update, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    'Latest Updated: ${_formatDate(material['lastUpdateDate'].toDate())} — ${_formatTime(material['lastUpdateDate'].toDate())}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Tap to edit',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.indigo[600],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 14,
                    color: Colors.indigo[600],
                  ),
                ],
              ),

            ],
          ),
        ),
      ),
    );
  }
}