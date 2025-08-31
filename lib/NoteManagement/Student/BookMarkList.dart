import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'NoteDetail.dart';

class BookMarkNotePage extends StatefulWidget {
  const BookMarkNotePage({super.key});

  @override
  State<BookMarkNotePage> createState() => _BookMarkNotePageState();
}

class _BookMarkNotePageState extends State<BookMarkNotePage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final Map<String, Color> _subjectColors = {
    'Bahasa Melayu': Colors.purple,
    'English': Colors.blue,
    'Mathematics': Colors.orange,
    'History': Colors.green,
    'Science': Colors.red,
  };

  List<Map<String, dynamic>> _bookmarkedMaterials = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchBookmarkedMaterials();
  }

  Future<void> _fetchBookmarkedMaterials() async {
    setState(() => _isLoading = true);

    final user = _auth.currentUser;
    if (user == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      // Check if user is student or educator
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
        final bookmarksSnapshot = await _firestore
            .collection(collection)
            .doc(userDocId)
            .collection('bookmarks')
            .orderBy('bookmarkedAt', descending: true)
            .get();

        List<Map<String, dynamic>> bookmarks = [];

        for (var bookmarkDoc in bookmarksSnapshot.docs) {
          final bookmarkData = bookmarkDoc.data();

          // Fetch the actual material data
          try {
            final materialDoc = await _firestore
                .collection('LearningMaterials')
                .doc(bookmarkData['materialSubject'])
                .collection(bookmarkData['materialChapter'])
                .doc(bookmarkData['materialId'])
                .get();

            if (materialDoc.exists) {
              final materialData = materialDoc.data()!;
              materialData['bookmarkId'] = bookmarkDoc.id;
              materialData['bookmarkedAt'] = bookmarkData['bookmarkedAt'];
              bookmarks.add(materialData);
            }
          } catch (e) {
            print('Error fetching material ${bookmarkData['materialId']}: $e');
          }
        }

        setState(() {
          _bookmarkedMaterials = bookmarks;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching bookmarked materials: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _removeBookmark(String bookmarkId, String materialTitle) async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      // Check if user is student or educator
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
        await _firestore
            .collection(collection)
            .doc(userDocId)
            .collection('bookmarks')
            .doc(bookmarkId)
            .delete();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Removed from bookmarks')),
        );

        _fetchBookmarkedMaterials(); // Refresh the list
      }
    } catch (e) {
      print('Error removing bookmark: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error removing bookmark')),
      );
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


  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.bookmark_border,
            size: 100,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No bookmarked materials',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Materials you bookmark will appear here',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookmarkCard(Map<String, dynamic> material) {
    final files = material['files'] as List<dynamic>? ?? [];
    final fileCount = files.length;

    return Card(
      color: Colors.white,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => NoteDetailPage(
                materialData: material,
              ),
            ),
          );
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
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.bookmark,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'remove') {
                            _removeBookmark(
                              material['bookmarkId'],
                              material['materialTitle'] ?? 'Unknown',
                            );
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'remove',
                            child: Row(
                              children: [
                                Icon(Icons.bookmark_remove, color: Colors.red),
                                SizedBox(width: 8),
                                Text('Remove Bookmark', style: TextStyle(color: Colors.red)),
                              ],
                            ),
                          ),
                        ],
                        icon: const Icon(Icons.more_vert),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Chapter: ${material['materialChapter'] ?? 'Unknown'}',
                style: TextStyle(fontSize: 14, color: Colors.grey[700]),
              ),

              const SizedBox(height: 12),

              Row(
                children: [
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
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.bookmark_added, size: 16, color: Colors.grey[600]),
                      const SizedBox(width: 4),

                      Text(
                        'Bookmarked at: ${_formatDate(material['bookmarkedAt'].toDate())} — ${_formatTime(material['bookmarkedAt'].toDate())}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Icon(Icons.attach_file, size: 16, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        '$fileCount file${fileCount != 1 ? 's' : ''}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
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
          'My Bookmarks',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => BookMarkNotePage()),
              );
            },
          ),
        ],
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Colors.indigo),
        ),
      )
          : _bookmarkedMaterials.isEmpty
          ? _buildEmptyState()
          : RefreshIndicator(
        onRefresh: _fetchBookmarkedMaterials,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _bookmarkedMaterials.length,
          itemBuilder: (context, index) {
            return _buildBookmarkCard(_bookmarkedMaterials[index]);
          },
        ),
      ),
    );
  }
}