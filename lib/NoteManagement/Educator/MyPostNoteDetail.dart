import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../Student/SelectedNoteDetail.dart';

class MyPostNoteDetailPage extends StatefulWidget {
  final Map<String, dynamic> materialData;

  const MyPostNoteDetailPage({
    super.key,
    required this.materialData,
  });

  @override
  State<MyPostNoteDetailPage> createState() => _NoteDetailPageState();
}

class _NoteDetailPageState extends State<MyPostNoteDetailPage> {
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

  @override
  void initState() {
    super.initState();
    _fetchEducatorData();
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

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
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
                onPressed: () {();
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
          'My Material Details',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 12,),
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
          ],
        ),
      ),
    );
  }
}