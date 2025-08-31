import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'NoteDetail.dart';

class EducatorPostedNoteListPage extends StatefulWidget {
  final String educatorId;
  final String educatorName;
  final String educatorImage;
  final String educatorQualification;
  final String educatorQualificationImage;

  const EducatorPostedNoteListPage({
    super.key,
    required this.educatorId,
    required this.educatorName,
    required this.educatorImage,
    required this.educatorQualification,
    required this.educatorQualificationImage,
  });

  @override
  State<EducatorPostedNoteListPage> createState() => _EducatorPostedNoteListPageState();
}

class _EducatorPostedNoteListPageState extends State<EducatorPostedNoteListPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final List<String> _subjects = ['Bahasa Melayu', 'English', 'Mathematics', 'History', 'Science'];

  final Map<String, Color> _subjectColors = {
    'Bahasa Melayu': Colors.purple,
    'English': Colors.blue,
    'Mathematics': Colors.orange,
    'History': Colors.green,
    'Science': Colors.red,
  };

  List<Map<String, dynamic>> _allNotes = [];
  bool _isLoading = true;
  String _selectedSubject = 'All';
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    print('EducatorPostedNoteListPage - Educator ID: ${widget.educatorId}');
    _loadEducatorNotes();
  }

  Future<void> _loadEducatorNotes() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    if (widget.educatorId.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'No educator ID provided';
      });
      return;
    }

    try {
      List<Map<String, dynamic>> notes = [];

      // Fetch notes from all subject collections
      for (String subject in _subjects) {
        print('Checking subject: $subject'); // Debug print

        final subjectRef = _firestore.collection('LearningMaterials').doc(subject);
        final subjectSnap = await subjectRef.get();

        if (subjectSnap.exists) {
          List<String> chapters = List<String>.from(subjectSnap.data()!['chapters'] ?? []);

          for (String chapter in chapters) {
            final querySnapshot = await subjectRef
                .collection(chapter)
                .where('educatorId', isEqualTo: widget.educatorId)
                .get();

            print('Found ${querySnapshot.docs.length} notes in $subject/$chapter'); // Debug print

            for (var doc in querySnapshot.docs) {
              final noteData = doc.data();
              noteData['documentId'] = doc.id;
              noteData['subject'] = subject;
              noteData['chapter'] = chapter;
              notes.add(noteData);
              print('Note: ${noteData['materialTitle']} by ${noteData['educatorId']}'); // Debug print
            }
          }
        }
      }

      // Sort by posted date
      notes.sort((a, b) {
        final aTime = a['postedDate'] as Timestamp?;
        final bTime = b['postedDate'] as Timestamp?;
        if (aTime == null || bTime == null) return 0;
        return bTime.compareTo(aTime);
      });

      setState(() {
        _allNotes = notes;
        _isLoading = false;
        if (notes.isEmpty) {
          _errorMessage = 'No notes found for this educator';
        }
      });

      print('Total notes loaded: ${notes.length}');
    } catch (e) {
      print('Error loading notes: $e');
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error loading notes: $e';
      });
    }
  }

  List<Map<String, dynamic>> get _filteredNotes {
    return _allNotes.where((note) {
      bool subjectMatch = _selectedSubject == 'All' || note['materialSubject'] == _selectedSubject;
      return subjectMatch;
    }).toList();
  }

  void _showQualificationDocument() {
    if (widget.educatorQualificationImage.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No qualification document available'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    try {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Container(
              padding: const EdgeInsets.all(20),
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.8,
                maxWidth: MediaQuery.of(context).size.width * 0.9,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Qualification Document',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Flexible(
                    child: InteractiveViewer(
                      panEnabled: true,
                      boundaryMargin: const EdgeInsets.all(20),
                      minScale: 0.5,
                      maxScale: 4,
                      child: Image.memory(
                        base64Decode(widget.educatorQualificationImage),
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.broken_image,
                                size: 60,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Unable to load document',
                                style: TextStyle(
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.educatorQualification,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error loading qualification document'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: CustomScrollView(
        slivers: [
          // Custom App Bar with Educator Info
          SliverAppBar(
            expandedHeight: 250,
            floating: false,
            pinned: true,
            backgroundColor: Colors.blue,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.blue[700]!, Colors.blue],
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 40),
                        CircleAvatar(
                          radius: 40,
                          backgroundColor: Colors.white,
                          backgroundImage: widget.educatorImage.isNotEmpty
                              ? MemoryImage(base64Decode(widget.educatorImage))
                              : null,
                          child: widget.educatorImage.isEmpty
                              ? Icon(
                            Icons.person,
                            color: Colors.blue,
                            size: 40,
                          )
                              : null,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.educatorName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () => _showQualificationDocument(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.educatorQualification,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.95),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.verified_user,
                                  color: Colors.white.withOpacity(0.9),
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Stats Section
          if (!_isLoading && _allNotes.isNotEmpty)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.all(20),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      spreadRadius: 1,
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem(
                      icon: Icons.library_books,
                      label: 'Materials Published',
                      value: '${_allNotes.length}',
                      color: Colors.blue,
                    ),
                    Container(
                      height: 60,
                      width: 1,
                      color: Colors.grey[300],
                    ),
                    _buildStatItem(
                      icon: Icons.book,
                      label: 'Published Subjects',
                      value: '${_allNotes.map((n) => n['materialSubject']).toSet().length}',
                      color: Colors.green,
                    ),
                  ],
                ),
              ),
            ),

          // Filter Section
          if (!_isLoading && _allNotes.isNotEmpty)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Filter Materials',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedSubject,
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem(
                              value: 'All',
                              child: Text('All Subjects'),
                            ),
                            ..._subjects.map((subject) => DropdownMenuItem(
                              value: subject,
                              child: Text(subject),
                            )),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _selectedSubject = value!;
                            });
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

          // Content based on state
          if (_isLoading)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_errorMessage.isNotEmpty)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 80,
                      color: Colors.red[300],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _errorMessage,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey[600],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _loadEducatorNotes,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          else if (_filteredNotes.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.note_outlined,
                        size: 80,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _allNotes.isEmpty
                            ? 'No materials posted yet'
                            : 'No materials match the selected filters',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                        (context, index) {
                      final note = _filteredNotes[index];
                      return _buildNoteCard(note);
                    },
                    childCount: _filteredNotes.length,
                  ),
                ),
              ),

          // Bottom padding
          const SliverToBoxAdapter(
            child: SizedBox(height: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildNoteCard(Map<String, dynamic> note) {
    final postedDate = note['postedDate'] as Timestamp?;
    final lastUpdateDate = note['lastUpdateDate'] as Timestamp?;
    final files = note['files'] as List<dynamic>? ?? [];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => NoteDetailPage(
                materialData: note,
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
              Text(
                note['materialTitle'] ?? 'Untitled Material',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Text(
                note['materialDescription'] ?? 'No description available',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.folder_outlined, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    'Chapter: ${note['materialChapter']}',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _subjectColors[note['materialSubject']] ?? Colors.grey,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      note['materialSubject'] ?? 'Unknown',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.attach_file, size: 16, color: Colors.grey[600]),
                        const SizedBox(width: 4),
                        Text(
                          '${files.length} file${files.length != 1 ? 's' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.visibility, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    '${note['totalViews'] ?? 0} Views',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Created at: ${_formatDate(postedDate!.toDate())} — ${_formatTime(postedDate.toDate())}',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              if (lastUpdateDate != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Latest Updated: ${_formatDate(lastUpdateDate.toDate())} — ${_formatTime(lastUpdateDate.toDate())}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ],
          ),
        ),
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
    return '$hour:$minute $period';
  }
}