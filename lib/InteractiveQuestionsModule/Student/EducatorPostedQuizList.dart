import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:learnly/InteractiveQuestionsModule/Student/QuizDetail.dart';

class EducatorQuizListPage extends StatefulWidget {
  final String educatorId;
  final String educatorName;
  final String educatorImage;
  final String educatorQualification;
  final String educatorQualificationImgae;

  const EducatorQuizListPage({
    super.key,
    required this.educatorId,
    required this.educatorName,
    required this.educatorImage,
    required this.educatorQualification,
    required this.educatorQualificationImgae,
  });

  @override
  State<EducatorQuizListPage> createState() => _EducatorQuizListPageState();
}

class _EducatorQuizListPageState extends State<EducatorQuizListPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final List<String> _subjects = ['BM', 'BI', 'Math', 'SJ', 'SC'];
  final Map<String, String> _subjectDisplayNames = {
    'BM': 'Bahasa Melayu',
    'BI': 'English',
    'Math': 'Mathematics',
    'SJ': 'Sejarah',
    'SC': 'Science',
  };

  final Map<String, Color> _subjectColors = {
    'BM': Colors.purple,
    'BI': Colors.blue,
    'Math': Colors.orange,
    'SJ': Colors.green,
    'SC': Colors.red,
  };

  Color _getLevelColor(int level) {
    switch (level) {
      case 1:
        return Colors.green;
      case 2:
        return Colors.blue;
      case 3:
        return Colors.purple;
      case 4:
        return Colors.orange;
      case 5:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  List<Map<String, dynamic>> _allQuizzes = [];
  bool _isLoading = true;
  String _selectedSubject = 'All';
  int _selectedLevel = 0;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    print('EducatorQuizListPage - Educator ID: ${widget.educatorId}');
    _loadEducatorQuizzes();
  }

  Future<void> _loadEducatorQuizzes() async {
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
      List<Map<String, dynamic>> quizzes = [];

      // Fetch quizzes from all subject collections
      for (String subject in _subjects) {
        print('Checking subject: $subject'); // Debug print

        final querySnapshot = await _firestore
            .collection('quiz')
            .doc(subject)
            .collection('quizzes')
            .where('educatorID', isEqualTo: widget.educatorId)
            .get();

        print('Found ${querySnapshot.docs.length} quizzes in $subject'); // Debug print

        for (var doc in querySnapshot.docs) {
          final quizData = doc.data();
          quizData['documentId'] = doc.id;
          quizData['subject'] = subject;
          quizzes.add(quizData);
          print('Quiz: ${quizData['quizTitle']} by ${quizData['educatorID']}'); // Debug print
        }
      }

      // Sort by created time
      quizzes.sort((a, b) {
        final aTime = a['createdTime'] as Timestamp?;
        final bTime = b['createdTime'] as Timestamp?;
        if (aTime == null || bTime == null) return 0;
        return bTime.compareTo(aTime);
      });

      setState(() {
        _allQuizzes = quizzes;
        _isLoading = false;
        if (quizzes.isEmpty) {
          _errorMessage = 'No quizzes found for this educator';
        }
      });

      print('Total quizzes loaded: ${quizzes.length}');
    } catch (e) {
      print('Error loading quizzes: $e');
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error loading quizzes: $e';
      });
    }
  }

  List<Map<String, dynamic>> get _filteredQuizzes {
    return _allQuizzes.where((quiz) {
      bool subjectMatch = _selectedSubject == 'All' || quiz['subject'] == _selectedSubject;
      bool levelMatch = _selectedLevel == 0 || quiz['quizLevel'] == _selectedLevel;
      return subjectMatch && levelMatch;
    }).toList();
  }

  void _showQualificationDocument() {
    if (widget.educatorQualificationImgae.isEmpty) {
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
                        base64Decode(widget.educatorQualificationImgae),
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
          if (!_isLoading && _allQuizzes.isNotEmpty)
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
                      icon: Icons.quiz,
                      label: 'Quizzes Published',
                      value: '${_allQuizzes.length}',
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
                      value: '${_allQuizzes.map((q) => q['subject']).toSet().length}',
                      color: Colors.green,
                    ),
                  ],
                ),
              ),
            ),

          // Filter Section
          if (!_isLoading && _allQuizzes.isNotEmpty)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Filter Quizzes',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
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
                                    child: Text(_subjectDisplayNames[subject]!),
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
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                value: _selectedLevel,
                                isExpanded: true,
                                items: [
                                  const DropdownMenuItem(
                                    value: 0,
                                    child: Text('All Levels'),
                                  ),
                                  ...List.generate(5, (index) => DropdownMenuItem(
                                    value: index + 1,
                                    child: Text('Level ${index + 1}'),
                                  )),
                                ],
                                onChanged: (value) {
                                  setState(() {
                                    _selectedLevel = value!;
                                  });
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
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
                      onPressed: _loadEducatorQuizzes,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          else if (_filteredQuizzes.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.quiz_outlined,
                        size: 80,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _allQuizzes.isEmpty
                            ? 'No quizzes posted yet'
                            : 'No quizzes match the selected filters',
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
                      final quiz = _filteredQuizzes[index];
                      return _buildQuizCard(quiz);
                    },
                    childCount: _filteredQuizzes.length,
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

  Widget _buildQuizCard(Map<String, dynamic> quiz) {
    final createdTime = quiz['createdTime'] as Timestamp?;
    final lastUpdateTime = quiz['lastUpdateTime'] as Timestamp?;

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
              builder: (context) => QuizDetailPage(
                quizData: quiz,
                educatorData: {
                  'userName': widget.educatorName,
                  'qualification': widget.educatorQualification,
                  'userPicture': widget.educatorImage,
                  'qualificationDocument': widget.educatorQualificationImgae,
                },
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
                quiz['quizTitle'] ?? 'Untitled Quiz',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),

              const SizedBox(height: 0),

              Row(
                children: [
                  Icon(Icons.folder_outlined, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    'Chapter: ${quiz['quizChapter']}',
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
                      color: _subjectColors[quiz['subject']] ?? Colors.grey,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _subjectDisplayNames[quiz['subject']] ?? quiz['subject'],
                      style: TextStyle(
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
                        Icon(Icons.signal_cellular_alt, size: 16, color: _getLevelColor(quiz['quizLevel'])),
                        const SizedBox(width: 4,),
                        Text('Level ${quiz['quizLevel']}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: _getLevelColor(quiz['quizLevel']),
                          ),
                        )
                      ]
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  Icon(Icons.quiz_outlined, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    '${quiz['questionCount']} Questions',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              Text(
                'Created at: ${_formatDate(createdTime!.toDate())} — ${_formatTime(createdTime.toDate())}',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'Latest Updated: ${_formatDate(lastUpdateTime!.toDate())} — ${_formatTime(lastUpdateTime.toDate())}',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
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
    return '$hour:$minute $period';
  }
}