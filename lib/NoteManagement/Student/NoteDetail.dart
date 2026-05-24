import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'EducatorPostedNoteList.dart';
import 'SelectedNoteDetail.dart';

class NoteDetailPage extends StatefulWidget {
  final Map<String, dynamic> materialData;

  const NoteDetailPage({
    super.key,
    required this.materialData,
  });

  @override
  State<NoteDetailPage> createState() => _NoteDetailPageState();
}

class _NoteDetailPageState extends State<NoteDetailPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final Map<String, Color> _subjectColors = {
    'Bahasa Melayu': Colors.purple,
    'English': Colors.blue,
    'Mathematics': Colors.orange,
    'History': Colors.green,
    'Science': Colors.red,
  };

  Map<String, dynamic>? _educatorData;
  bool _isBookmarked = false;
  bool _isLoadingBookmark = false;

  @override
  void initState() {
    super.initState();
    _fetchEducatorData();
    _checkBookmarkStatus();
  }

  Future<void> _fetchEducatorData() async {
    try {
      final educatorId = widget.materialData['educatorId'];
      if (educatorId != null) {
        final educatorQuery = await _firestore
            .collection('educators')
            .where('uid', isEqualTo: educatorId)
            .limit(1)
            .get();

        if (educatorQuery.docs.isNotEmpty) {
          setState(() {
            _educatorData = educatorQuery.docs.first.data();
          });
        }
      }
    } catch (e) {
      print('Error fetching educator data: $e');
    }
  }

  Future<void> _checkBookmarkStatus() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final studentQuery = await _firestore
          .collection('students')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();

      final educatorQuery = await _firestore
          .collection('educators')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();

      String? userDocId;
      String? collection;

      if (studentQuery.docs.isNotEmpty) {
        userDocId = studentQuery.docs.first.id;
        collection = 'students';
      } else if (educatorQuery.docs.isNotEmpty) {
        userDocId = educatorQuery.docs.first.id;
        collection = 'educators';
      }

      if (userDocId != null && collection != null) {
        final bookmarkDoc = await _firestore
            .collection(collection)
            .doc(userDocId)
            .collection('bookmarks')
            .doc(widget.materialData['materialId'])
            .get();

        setState(() {
          _isBookmarked = bookmarkDoc.exists;
        });
      }
    } catch (e) {
      print('Error checking bookmark status: $e');
    }
  }

  Future<void> _toggleBookmark() async {
    final user = _auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to bookmark materials')),
      );
      return;
    }

    setState(() => _isLoadingBookmark = true);

    try {
      final studentQuery = await _firestore
          .collection('students')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();

      final educatorQuery = await _firestore
          .collection('educators')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();

      String? userDocId;
      String? collection;

      if (studentQuery.docs.isNotEmpty) {
        userDocId = studentQuery.docs.first.id;
        collection = 'students';
      } else if (educatorQuery.docs.isNotEmpty) {
        userDocId = educatorQuery.docs.first.id;
        collection = 'educators';
      }

      if (userDocId != null && collection != null) {
        final bookmarkRef = _firestore
            .collection(collection)
            .doc(userDocId)
            .collection('bookmarks')
            .doc(widget.materialData['materialId']);

        if (_isBookmarked) {
          await bookmarkRef.delete();
          setState(() => _isBookmarked = false);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Bookmark removed')),
            );
          }
        } else {
          await bookmarkRef.set({
            'materialId': widget.materialData['materialId'],
            'materialTitle': widget.materialData['materialTitle'],
            'materialSubject': widget.materialData['materialSubject'],
            'materialChapter': widget.materialData['materialChapter'],
            'materialType': widget.materialData['materialType'],
            'educatorName': widget.materialData['educatorName'],
            'bookmarkedAt': FieldValue.serverTimestamp(),
          });
          setState(() => _isBookmarked = true);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Material bookmarked')),
            );
          }
        }
      }
    } catch (e) {
      print('Error toggling bookmark: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    } finally {
      setState(() => _isLoadingBookmark = false);
    }
  }

  Future<void> _updateViewCount() async {
    try {
      final subject = widget.materialData['materialSubject'];
      final chapter = widget.materialData['materialChapter'];
      final materialId = widget.materialData['materialId'];

      if (subject != null && chapter != null && materialId != null) {
        await _firestore
            .collection('LearningMaterials')
            .doc(subject)
            .collection(chapter)
            .doc(materialId)
            .update({
          'totalViews': FieldValue.increment(1),
        });

        setState(() {
          widget.materialData['totalViews'] = (widget.materialData['totalViews'] ?? 0) + 1;
        });
      }
    } catch (e) {
      print('Error updating view count: $e');
    }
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

  Widget _buildEducatorCard() {
    if (_educatorData == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    ImageProvider? imageProvider;
    final profileImageBase64 = _educatorData!['userPicture'];
    if (profileImageBase64 != null && profileImageBase64.isNotEmpty) {
      try {
        final bytes = base64Decode(profileImageBase64);
        imageProvider = MemoryImage(bytes);
      } catch (e) {
        print('Error decoding profile image: $e');
      }
    }

    return Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => EducatorPostedNoteListPage(
                educatorId: widget.materialData['educatorId'] ?? '',
                educatorName: _educatorData!['userName'] ?? 'Unknown Educator',
                educatorImage: _educatorData!['userPicture'] ?? '',
                educatorQualification: _educatorData!['qualification'] ?? 'Unknown Qualification',
                educatorQualificationImage: _educatorData!['qualificationDocument'] ?? '',
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.grey[300],
                  image: imageProvider != null
                      ? DecorationImage(
                    image: imageProvider,
                    fit: BoxFit.cover,
                  )
                      : null,
                ),
                child: imageProvider == null
                    ? Icon(
                  Icons.person,
                  size: 30,
                  color: Colors.grey[600],
                )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _educatorData!['userName'] ?? 'Unknown Educator',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _educatorData!['institution'] ?? 'Unknown Institution',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                    if (_educatorData!['qualification'] != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        _educatorData!['qualification'],
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: Colors.grey[400],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMaterialInfo() {
    final material = widget.materialData;
    final files = material['files'] as List<dynamic>? ?? [];
    final fileCount = files.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                material['materialTitle'] ?? 'Untitled',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: _subjectColors[material['materialSubject']],
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                material['materialSubject'] ?? 'Unknown Chapter',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),

        Text(
          'Chapter: ${material['materialChapter'] ?? 'Unknown Chapter'}',
          style: const TextStyle(fontSize: 15),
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

        const SizedBox(height: 36),

        const Text(
          'Description: ',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),

        Card(
          color: Colors.white70,
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,

                  children: [
                    Expanded(
                      child: Text(
                        material['materialDescription'] ?? 'No description available',
                        style: TextStyle(fontSize: 14, color: Colors.grey[5]),
                        softWrap: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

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

        const SizedBox(height: 8),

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

        const SizedBox(height: 25),

        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  _updateViewCount();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SelectedNoteDetailPage(
                        materialData: widget.materialData,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.visibility, color: Colors.white70,),
                label: const Text('View Detail'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Material Details',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              _isBookmarked ? Icons.bookmark : Icons.bookmark_border,
              color: _isBookmarked ? Colors.amber : Colors.amber.shade200,
            ),
            onPressed: _isLoadingBookmark ? null : _toggleBookmark,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              color: Colors.grey[50],
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _buildMaterialInfo(),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Posted by',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            _buildEducatorCard(),
          ],
        ),
      ),
    );
  }
}